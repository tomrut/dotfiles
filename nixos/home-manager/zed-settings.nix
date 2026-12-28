{
  pkgs,
  lib,
  config,
  ...
}:

{

  programs.zed-editor = {
    enable = true;

    userSettings = {
      project_panel = {
        dock = "left";
      };

      base_keymap = "JetBrains";
      ui_font_size = 16;
      buffer_font_size = 16;
      max_tabs = 8;

      code_lens = "on";

      theme = {
        mode = "dark";
        light = "Ayu Light";
        dark = "Ayu Dark";
      };

      telemetry = {
        # Send debug info like crash reports.
        diagnostics = false;
        # Send anonymized usage data like what languages you're using Zed with.
        metrics = false;
        # Allow sending requests to Anthropic models that cannot be offered with
        # Zero Data Retention
        anthropic_retention = false;
      };

      node = {
        path = lib.getExe pkgs.nodejs_24;
        npm_path = lib.getExe' pkgs.nodejs "pnpm";
      };

      lsp = {
        # rust-analyzer = {
        #   binary = {
        #     # path = lib.getExe pkgs.rust-analyzer;
        #     path_lookup = true;
        #   };
        # };
        nixd = {
          binary = {
            path = "${pkgs.nixd}/bin/nixd";
          };
        };

        typescript-language-server = {
          binary = {
            path = "${pkgs.typescript-language-server}/bin/typescript-language-server";
            arguments = [ "--stdio" ];
          };
          initialization_options = {
            preferences = {
              includeInlayParameterNameHints = "all";
              includeInlayParameterNameHintsWhenArgumentMatchesName = true;
              includeInlayFunctionParameterTypeHints = true;
              includeInlayVariableTypeHints = true;
              includeInlayVariableTypeHintsWhenTypeMatchesName = true;
              includeInlayPropertyDeclarationTypeHints = true;
              includeInlayFunctionLikeReturnTypeHints = true;
              includeInlayEnumMemberValueHints = true;
            };
          };
        };

        tailwindcss-intellisense-css = {
          binary = {
            path = "${pkgs.tailwindcss-language-server}/bin/tailwindcss-language-server";
          };
          settings = {
            classFunctions = [
              "cva"
              "cx"
            ];
            experimental = {
              classRegex = [
                "\\.className\\s*[+]?=\\s*['\"]([^'\"]*)['\"]"
                "\\.setAttributeNS\\(.*,\\s*['\"]class['\"],\\s*['\"]([^'\"]*)['\"]"
                "\\.setAttribute\\(['\"]class['\"],\\s*['\"]([^'\"]*)['\"]"
                "\\.classList\\.add\\(['\"]([^'\"]*)['\"]"
                "\\.classList\\.remove\\(['\"]([^'\"]*)['\"]"
                "\\.classList\\.toggle\\(['\"]([^'\"]*)['\"]"
                "\\.classList\\.contains\\(['\"]([^'\"]*)['\"]"
                "\\.classList\\.replace\\(\\s*['\"]([^'\"]*)['\"]"
                "\\.classList\\.replace\\([^,)]+,\\s*['\"]([^'\"]*)['\"]"
              ];
            };
          };
        };

        emmet-language-server = {
          binary = {
            path = "${pkgs.emmet-language-server}/bin/emmet-language-server";
            arguments = [ "--stdio" ];
          };
        };

        jdtls = {
          settings = {
            java_home = "${pkgs.jdk21}";
            lombok_support = true;
            jdk_auto_download = false;
            min_memmory = "1G";
            max_memmory = "2G";

            initialization_options = {
              settings = {
                java = {
                  configuration = {
                    runtimes = [
                      {
                        name = "JavaSE-21";
                        path = "${pkgs.jdk21}";
                        default = true;
                      }
                    ];
                  };
                };
              };
            };
          };
        };
      };

      languages = {
        "Java" = {
          language_servers = [ "jdtls" ];
        };

        "Nix" = {
          format_on_save = "on";
          formatter = {
            external = {
              command = "nixfmt";
              arguments = [
                "--filename"
                "{buffer_path}"
              ];
            };
          };
        };

        "Python" = {
          "language_servers" = [
            "ty"
            "pyrefly"
            "!basedpyright"
          ];

          "code_actions_on_format" = {
            "source.organizeImports.ruff" = true;
          };
          "formatter" = {
            "language_server" = {
              "name" = "ruff";
            };
          };
        };

        TypeScript.language_servers = [
          "tailwindcss-intellisense-css"
          "typescript-language-server"
          "!eslint"
          "!typescript-ls"
          "!vtsls"
          "..."
        ];
        TSX.language_servers = [
          "tailwindcss-intellisense-css"
          "typescript-language-server"
          "!eslint"
          "!typescript-ls"
          "!vtsls"
          "..."
        ];
        JavaScript.language_servers = [
          "typescript-language-server"
          "!typescript-ls"
          "!vtsls"
        ];
        CSS = {
          language_servers = [
            "tailwindcss-intellisense-css"
            "vscode-css-language-server"
            "!eslint"
            "!vtsls"
            "!typescript-ls"
            "..."
          ];
        };
      };
    };

    extensions = [
      "nix"
      "html"
      "tsgo"
      "java"
      "emmet"
      # react-typescript-snippets
    ];

  };

  xdg.dataFile."applications/dev.zed.Zed.desktop" = {
    force = true;

    text =
      builtins.replaceStrings
        [ "Exec=zeditor" ]
        [
          "Exec=${config.home.profileDirectory}/bin/nixGLIntel ${config.home.profileDirectory}/bin/zeditor"
        ]
        (builtins.readFile "${pkgs.zed-editor}/share/applications/dev.zed.Zed.desktop");
  };

}
