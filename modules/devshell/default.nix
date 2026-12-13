{
  den,
  inputs,
  ...
}: {
  readme.sections.development = {
    title = "Development & Workflow";

    sections.commands = {
      title = "Commands";

      text = ''
        Inside the devshell (`nix develop`), `den.lib.nh.denShell` exposes
        `nh` wrapper commands for targets matching the current system
        (defaulting to `build`, e.g., `<os-target> test --ask` or
        `<target> switch --ask`), alongside `deploy` (`pkgs.deploy-rs`),
        formatters, and git hooks.

        ```sh
        # Enter devshell
        nix develop

        # Deploy a configured remote host (e.g. glacier)
        deploy .#glacier

        # Regenerate flake.nix and README.md
        nix run .#write-flake
        nix run .#write-files

        # Format and run checks
        nix fmt
        nix flake check
        ```
      '';
    };
  };

  imports = [(inputs.devshell + "/flake-module.nix")];

  flake-file.inputs = {
    devshell = {
      url = "github:numtide/devshell";
      flake = false;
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
      packages = [pkgs.deploy-rs];

      packagesFrom = [
        config.pre-commit.devShell
        config.treefmt.build.devShell
        denShell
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
