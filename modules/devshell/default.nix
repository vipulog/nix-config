{
  den,
  inputs,
  ...
}: {
  imports = [inputs.devshell.flakeModule];

  flake-file.inputs = {
    devshell = {
      url = "github:numtide/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  perSystem = {
    pkgs,
    config,
    ...
  }: let
    denShell = den.lib.nh.denShell {fromFlake = true;} pkgs;
  in {
    devshells.default = {
      packagesFrom = [
        config.pre-commit.devShell
        config.treefmt.build.devShell
        denShell
      ];

      commands = [
        {
          name = "fmt";
          help = "formats the code";
          command = "nix fmt $@";
        }
      ];

      devshell.startup = {
        header.text = ''
          echo
          echo "==== devshell startup ===="
          echo
        '';

        pre-commit-shell-hook = {
          deps = ["header"];

          text = ''
            echo "[RUN ] pre-commit-shell-hook"
            ${config.pre-commit.shellHook}
            echo "[DONE] pre-commit-shell-hook"
            echo
          '';
        };

        footer = {
          deps = ["pre-commit-shell-hook"];

          text = ''
            echo "==== ready ===="
            echo
          '';
        };
      };
    };
  };
}
