{
  pkgs,
  config,
  ...
}:

{

  imports = [
    ./zed-settings.nix
  ];

  home.packages = with pkgs; [

    # necessary for zed editor

    # nix development
    nil
    nixd
    nixfmt

    # typescript development
    typescript-language-server
    tailwindcss-language-server
    vscode-langservers-extracted
    emmet-language-server
    yaml-language-server
    jdt-language-server

    # python development
    ruff
    pyrefly
    ty
  ];

  programs.zed-editor = {
    enable = true;
  };
}
