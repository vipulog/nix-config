{
  den,
  lib,
  ...
}: {
  readme.sections.den.sections.nix-substituters = {
    order = 550;
    title = "Substituter Collection & Pipes (`nix-substituters`)";

    text = ''
      [`modules/den/features/nix/`](modules/den/features/nix/) declares
      `den.quirks.nix-substituters` so any aspect can emit
      `{ substituter, key ? null }` entries under `nix-substituters` (for
      example `nix-community.cachix.org`, `nvf.cachix.org`, or
      `redirector.cachix.org`).

      - **`den.aspects.nix`** applies deduplicated `extra-substituters` and
        `extra-trusted-public-keys` on `os`, and applies `nix.settings` on
        `homeManager` only for standalone homes (`osConfig == null`).
      - **`den.policies.user-substituters-to-host`** (wired in
        [`modules/den/users/default.nix`](modules/den/users/default.nix)) matches
        hosted users (`host ? class && home == null`) and exposes their
        `nix-substituters` up to the host via `policy.pipe.expose`.

      This prevents duplicate `extra-substituters` across `/etc/nix/nix.conf`
      and `~/.config/nix/nix.conf`, ensures user-scoped caches reach the host
      daemon across the strict user-to-host boundary, and keeps standalone
      Home Manager targets configured.
    '';
  };

  den = {
    quirks.nix-substituters = {
      description = "Nix binary caches collected from aspects.";
    };

    policies.user-substituters-to-host = {
      host ? null,
      home ? null,
      ...
    }: let
      isHostUser = host ? class && home == null;
    in
      lib.optional isHostUser (
        den.lib.policy.pipe.from "nix-substituters" [
          den.lib.policy.pipe.expose
        ]
      );

    aspects.nix = let
      mkSettings = {
        lib,
        nix-substituters,
      }: {
        connect-timeout = 5;
        fallback = true;

        experimental-features = [
          "nix-command"
          "flakes"
        ];

        min-free = 128000000;
        max-free = 1000000000;

        extra-substituters = lib.pipe nix-substituters [
          (lib.catAttrs "substituter")
          lib.unique
        ];

        extra-trusted-public-keys = lib.pipe nix-substituters [
          (lib.catAttrs "key")
          (lib.filter (k: k != null))
          lib.unique
        ];
      };
    in {
      nix-substituters = _: [
        {
          substituter = "https://nix-community.cachix.org";
          key = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
        }
      ];

      os = {
        lib,
        nix-substituters,
        ...
      }: {
        nix.settings = mkSettings {
          inherit lib nix-substituters;
        };
      };

      nixos = {
        nix = {
          settings = {
            trusted-users = ["root" "@wheel"];
          };

          gc = {
            automatic = true;
            options = "--delete-older-than 14d";
            dates = ["Sun 03:00"];
            persistent = true;
            randomizedDelaySec = "15min";
          };

          optimise = {
            automatic = true;
            dates = ["Mon 03:00"];
            persistent = true;
            randomizedDelaySec = "15min";
          };
        };
      };

      darwin = {
        nix = {
          settings = {
            trusted-users = ["root" "@admin"];
          };

          gc = {
            automatic = true;
            options = "--delete-older-than 14d";

            interval = [
              {
                Weekday = 0;
                Hour = 3;
                Minute = 0;
              }
            ];
          };

          optimise = {
            automatic = true;

            interval = [
              {
                Weekday = 1;
                Hour = 3;
                Minute = 0;
              }
            ];
          };
        };
      };

      homeManager = {
        lib,
        pkgs,
        osConfig ? null,
        nix-substituters,
        ...
      }: {
        nix = {
          package = lib.mkDefault pkgs.nix;

          settings = lib.mkIf (osConfig == null) (
            mkSettings {inherit lib nix-substituters;}
          );

          gc = {
            automatic = true;
            options = "--delete-older-than 14d";

            dates =
              if pkgs.stdenv.hostPlatform.isDarwin
              then "weekly"
              else ["Sat 03:00"];

            persistent = true;
            randomizedDelaySec = "1h";
          };
        };
      };

      persist-user = {
        directories = {
          ".local/state/nix".enable = true;
          ".cache/nix".enable = true;
        };
      };
    };
  };
}
