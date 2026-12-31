#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 STREAM_URL" >&2
  exit 2
fi

URL=$1

if [[ "$URL" == *$'\n'* ]]; then
  echo "The URL must not contain a newline." >&2
  exit 2
fi

if ! command -v mpg123 >/dev/null; then
  echo "mpg123 is not installed. Install it with: sudo apt install mpg123" >&2
  exit 1
fi

if ! python3 -c 'import dbus_next' >/dev/null 2>&1; then
  echo "Install the MPRIS bridge dependency with: sudo apt install python3-dbus-next" >&2
  exit 1
fi

RUNTIME_DIR=${XDG_RUNTIME_DIR:-/tmp}
WORK_DIR=$(mktemp -d "$RUNTIME_DIR/mpg123-mpris.XXXXXX")
FIFO="$WORK_DIR/control.fifo"
MPG123_PID=

cleanup() {
  if [[ -n "${MPG123_PID:-}" ]] && kill -0 "$MPG123_PID" 2>/dev/null; then
    kill -TERM "$MPG123_PID" 2>/dev/null || true

    # Give mpg123 up to 2 seconds to exit cleanly.
    for _ in {1..20}; do
      kill -0 "$MPG123_PID" 2>/dev/null || break
      sleep 0.1
    done

    # Force it to exit if it is still running.
    if kill -0 "$MPG123_PID" 2>/dev/null; then
      kill -KILL "$MPG123_PID" 2>/dev/null || true
    fi

    wait "$MPG123_PID" 2>/dev/null || true
  fi

  rm -rf "${WORK_DIR:-}"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if (($# == 0)); then
  echo "Usage: $0 FILE_OR_URL [FILE_OR_URL ...]" >&2
  exit 2
fi

TRACKS=("$@")

mpg123 -Z -R --fifo "$FIFO" 2>&1 >/dev/null &

MPG123_PID=$!

# Wait briefly for mpg123 to create/open its control FIFO.
for _ in {1..50}; do
  [[ -p "$FIFO" ]] && break
  kill -0 "$MPG123_PID" 2>/dev/null || {
    # cat "$LOG" >&2
    echo "mpg123 exited before creating its control FIFO." >&2
    exit 1
  }
  sleep 0.1
done

if [[ ! -p "$FIFO" ]]; then
  #cat "$LOG" >&2
  echo "mpg123 did not create the expected FIFO: $FIFO" >&2
  exit 1
fi

printf 'LOAD %s\n' "$URL" >"$FIFO"

MPG123_FIFO="$FIFO" python3 - "${TRACKS[@]}" <<'PY'
import asyncio
import os
import sys

from dbus_next.aio import MessageBus
from dbus_next.constants import PropertyAccess
from dbus_next.service import ServiceInterface, dbus_property, method

FIFO = os.environ["MPG123_FIFO"]
BUS_NAME = "org.mpris.MediaPlayer2.mpg123"
OBJECT_PATH = "/org/mpris/MediaPlayer2"


class Root(ServiceInterface):
    def __init__(self):
        super().__init__("org.mpris.MediaPlayer2")

    @dbus_property(access=PropertyAccess.READ)
    def Identity(self) -> "s":
        return "mpg123"

    @dbus_property(access=PropertyAccess.READ)
    def CanQuit(self) -> "b":
        return False

    @dbus_property(access=PropertyAccess.READ)
    def CanRaise(self) -> "b":
        return False

    @dbus_property(access=PropertyAccess.READ)
    def HasTrackList(self) -> "b":
        return False


class Player(ServiceInterface):
    def __init__(self, tracks):
        super().__init__("org.mpris.MediaPlayer2.Player")
        self.tracks = tracks
        self.index = 0
        self.status = "Playing"
        self.send_load(self.tracks[0])

    def send_load(self, path):
        with open(FIFO, "w", buffering=1) as fifo:
            fifo.write(f"LOAD {path}\n")

    def update_navigation_properties(self):
        self.emit_properties_changed({
            "CanGoNext": self.index < len(self.tracks) - 1,
            "CanGoPrevious": self.index > 0,
        })

    @method()
    def Next(self):
        if self.index < len(self.tracks) - 1:
            self.index += 1
            self.send_load(self.tracks[self.index])
            self.update_navigation_properties()

    @method()
    def Previous(self):
        if self.index > 0:
            self.index -= 1
            self.send_load(self.tracks[self.index])
            self.update_navigation_properties()


    @dbus_property(access=PropertyAccess.READ)
    def CanGoNext(self) -> "b":
        return self.index < len(self.tracks) - 1

    @dbus_property(access=PropertyAccess.READ)
    def CanGoPrevious(self) -> "b":
        return self.index > 0

    def send(self):
        with open(FIFO, "w", buffering=1) as fifo:
            fifo.write("PAUSE\n")

    def set_status(self, status):
        self.status = status
        self.emit_properties_changed({"PlaybackStatus": status})

    @method()
    def PlayPause(self):
        self.send()
        self.set_status("Paused" if self.status == "Playing" else "Playing")

    @method()
    def Pause(self):
        if self.status == "Playing":
            self.send()
            self.set_status("Paused")

    @method()
    def Play(self):
        if self.status != "Playing":
            self.send()
            self.set_status("Playing")

    def send_key(self, key):
        with open(FIFO, "w") as fifo:
            fifo.write(key)


    def send_load(self, path):
        with open(FIFO, "w", buffering=1) as fifo:
            fifo.write(f"LOAD {path}\n")
        self.set_status("Playing")

    @dbus_property(access=PropertyAccess.READ)
    def PlaybackStatus(self) -> "s":
        return self.status

    @dbus_property(access=PropertyAccess.READ)
    def CanControl(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanPlay(self) -> "b":
        return True

    @dbus_property(access=PropertyAccess.READ)
    def CanPause(self) -> "b":
        return True


async def main():
    url_mode = os.environ.get("url_mode") == "1"
    bus = await MessageBus().connect()
    await bus.request_name(BUS_NAME)

    tracks = sys.argv[1:]
    player = Player(tracks)
    bus.export(OBJECT_PATH, Root())
    bus.export(OBJECT_PATH, player)
    print("mpg123 MPRIS controls ready. Press Ctrl-C to stop.", flush=True)
    await asyncio.get_running_loop().create_future()


try:
    asyncio.run(main())
except KeyboardInterrupt:
    pass
except Exception as exc:
    print(f"MPRIS bridge error: {exc}", file=sys.stderr)
    sys.exit(1)
PY

#cat "$LOG" >&2
