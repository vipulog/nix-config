{
  inputs,
  lib,
  ...
}: {
  flake-file.inputs = {
    nvf = {
      url = "github:notashelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  den.aspects.neovim = let
    sharedModule = {pkgs, ...}: {
      nix.settings = {
        extra-substituters = [
          "https://nvf.cachix.org"
        ];

        extra-trusted-public-keys = [
          "nvf.cachix.org-1:GMQWiUhZ6ux9D5CvFFMwnc2nFrUHTeGaXRlVBXo+naI="
        ];
      };

      programs.nvf = {
        enable = true;

        settings.vim = {
          searchCase = "smart";
          syntaxHighlighting = true;

          keymaps = [
            {
              key = "-";
              mode = "n";
              action = "<cmd>Oil<CR>";
              desc = "Open parent directory";
            }
          ];

          clipboard = {
            enable = true;
            providers.wl-copy.enable = pkgs.stdenv.hostPlatform.isLinux;
          };

          theme = {
            enable = true;
            transparent = true;
          };

          languages = {
            enableFormat = true;

            bash.enable = true;
            clang.enable = true;
            cmake.enable = true;
            css.enable = true;
            env.enable = true;
            go.enable = true;
            html.enable = true;
            java.enable = true;
            jinja.enable = true;
            jq.enable = true;
            json.enable = true;
            just.enable = true;
            lua.enable = true;
            markdown.enable = true;
            nix.enable = true;
            python.enable = true;
            qml.enable = true;
            rust.enable = true;
            scss.enable = true;
            sql.enable = true;
            svelte.enable = true;
            toml.enable = true;
            tsx.enable = true;
            typescript.enable = true;
            typst.enable = true;
            vue.enable = true;
            yaml.enable = true;
          };

          lsp = {
            enable = true;
            formatOnSave = true;

            lspconfig.enable = true;
            trouble.enable = true;
          };

          treesitter = {
            enable = true;
          };

          autocomplete = {
            blink-cmp.enable = true;
          };

          telescope = {
            enable = true;
          };

          formatter = {
            conform-nvim.enable = true;
          };

          diagnostics = {
            enable = true;
            nvim-lint.enable = true;
          };

          mini = {
            basics = {
              enable = true;

              setupOpts = {
                options = {
                  basic = true;
                  extra_ui = true;
                };

                mappings = {
                  basic = true;
                  windows = true;
                  move_with_alt = true;
                };

                autocommands = {
                  basic = true;
                };
              };
            };

            icons.enable = true;
          };

          utility = {
            oil-nvim = {
              enable = true;
              gitStatus.enable = true;
            };
          };

          notify = {
            nvim-notify = {
              enable = true;
              setupOpts.background_colour = "#000000";
            };
          };

          notes = {
            neorg.enable = true;
            todo-comments.enable = true;
          };

          visuals = {
            indent-blankline = {
              enable = true;
              setupOpts.indent.char = "╎";
            };
          };

          statusline.lualine = {
            enable = true;

            setupOpts.sections = let
              emptySep = {
                left = "";
                right = "";
              };

              filename = {
                "@1" = "filename";
                path = 1;
              };

              mkComponent = item: let
                component =
                  if builtins.isAttrs item
                  then item
                  else {"@1" = item;};
              in
                component // {separator = emptySep;};
            in
              lib.mapAttrs (_: map mkComponent) {
                lualine_a = ["mode"];
                lualine_b = ["filetype" filename];
                lualine_c = ["diff"];
                lualine_x = ["diagnostics"];
                lualine_y = ["branch"];
                lualine_z = ["location"];
              };
          };

          terminal = {
            toggleterm = {
              enable = true;
              lazygit.enable = true;
            };
          };

          git = {
            gitsigns.enable = true;
          };

          extraPackages = [
            pkgs.git
            pkgs.luajitPackages.tree-sitter-cli
            pkgs.ripgrep
            pkgs.fd
          ];
        };
      };
    };
  in {
    os = {
      imports = [sharedModule];

      environment.variables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      };
    };

    nixos = {
      imports = [inputs.nvf.nixosModules.default];
    };

    darwin = {
      imports = [inputs.nvf.darwinModules.default];
    };

    homeManager = {
      imports = [
        inputs.nvf.homeModules.default
        sharedModule
      ];

      systemd.user.sessionVariables = {
        EDITOR = "nvim";
        VISUAL = "nvim";
      };
    };

    persist-user = {
      directories = {
        ".local/share/nvf".enable = true;
        ".local/state/nvf".enable = true;
      };
    };
  };
}
