{
  den.aspects.lazygit = let
    sharedModule = {
      lib,
      pkgs,
      ...
    }: {
      programs.lazygit = {
        enable = true;

        settings = {
          git.diffRenderers = [
            {
              name = "delta";

              command = lib.concatStringsSep " " [
                "${pkgs.delta}/bin/delta"
                "--dark"
                "--paging=never"
              ];
            }

            {
              name = "difft";
              type = "extDiff";

              command = lib.concatStringsSep " " [
                "${pkgs.difftastic}/bin/difft"
                "--color=always"
                "--background={{colorScheme}}"
                "--context={{diffContext}}"
              ];
            }
          ];

          gui = {
            expandFocusedSidePanel = true;
            nerdFontsVersion = "3";
          };
        };
      };
    };
  in {
    nixos = {
      imports = [sharedModule];
    };

    darwin = {pkgs, ...}: {
      environment.systemPackages = [pkgs.lazygit];
    };

    homeManager = {
      imports = [sharedModule];
    };

    persist-user = {
      directories = {
        ".local/state/lazygit".enable = true;
      };
    };
  };
}
