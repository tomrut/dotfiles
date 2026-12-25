#!/usr/bin/env bash

date=$(date +%d\ %B\ %Y\ ❙\ \ \ %H:%M)

coretemp_min_max() {
  local dir label_file input_file label value min= max=

  for dir in /sys/class/hwmon/hwmon*; do
    [[ -r "$dir/name" && $(<"$dir/name") == coretemp ]] || continue

    for label_file in "$dir"/temp*_label; do
      [[ -r "$label_file" ]] || continue
      label=$(<"$label_file")
      [[ "$label" == "Core "* ]] || continue

      input_file="${label_file%_label}_input"
      [[ -r "$input_file" ]] || continue
      value=$(<"$input_file")
      [[ "$value" =~ ^[0-9]+$ ]] || continue

      if [[ -z "$min" || "$value" -lt "$min" ]]; then min=$value; fi
      if [[ -z "$max" || "$value" -gt "$max" ]]; then max=$value; fi
    done
  done

  [[ -n "$min" ]] || return 1

  # Output rounded whole °C as min,max
  awk -v min="$min" -v max="$max" \
    'BEGIN { printf "%.0f-%.0f\n", min / 1000, max / 1000 }'
}

max_thermal_zone_temp() {
  local max= file temp

  for file in /sys/class/thermal/thermal_zone*/temp; do
    [[ -r "$file" ]] || continue
    temp=$(<"$file")
    [[ "$temp" =~ ^[0-9]+$ ]] || continue

    if [[ -z "$max" || "$temp" -gt "$max" ]]; then
      max=$temp
    fi
  done

  [[ -n "$max" ]] || return 1
  # Thermal-zone values are usually millidegrees Celsius; print °C.
  awk -v max="$max" 'BEGIN { printf "%.0f", max / 1000 }'
}

battery() {
  local bat_no=$1
  if [ -f "/sys/class/power_supply/BAT${bat_no}/status" ]; then
    prct=$(cat "/sys/class/power_supply/BAT${bat_no}/capacity")
    chrg=$(cat "/sys/class/power_supply/BAT${bat_no}/status")

    if [[ $chrg != "Charging" && $prct -lt 20 ]]; then
      swaynag -m "Your battery level is low ${prct} %"
    fi

    if [[ $chrg != "Charging" && $prct -lt 10 ]]; then
      systemctl shutdown
    fi

    icon=" "
    echo " ${icon}  ${prct}% ${chrg} ❙"
  else
    echo ""
  fi
}

act_brightness=""
if [ -e "/sys/class/backlight/intel_backlight/actual_brightness" ]; then
  cur_brightness=$(cat /sys/class/backlight/intel_backlight/actual_brightness)
  max_brightness=$(cat /sys/class/backlight/intel_backlight/max_brightness)
  act_brightness="❙ 💡 $((100 * cur_brightness / max_brightness))% "
fi

bat0=$(battery 0)
bat1=$(battery 1)
cpu_temp="$(coretemp_min_max)°C $(max_thermal_zone_temp)°C"

mem=$(free -m | grep -E "Pami|Mem" | awk '{print ($3/$2)*100}')
mem_rounded=$(printf "%.0f" "${mem/./,}")
cpu_util=$(vmstat 1 2 | tail -1 | awk '{print 100 - $15""}')
sound_volume=$(pulsemixer --get-volume | awk '{print $2}')
#playing=$(playerctl metadata --format '{{ playerName }}: {{ artist }} - {{ title }} {{ duration(position) }}|{{ duration(mpris:length) }}')
# sound_volume=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | cut -d : -f 2)

echo "❙ 💎 ${cpu_util}% ❙   $mem_rounded% ❙ 🌡 ${cpu_temp} $act_brightness ❙ 🎧 ${sound_volume}% ${playing} ❙${bat0}${bat1} ${date} ❙"
