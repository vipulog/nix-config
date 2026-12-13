{
  den,
  lib,
  ...
}: {
  readme.sections.den.sections.nix-substituters = {
    title = "Substituter Collection & Routing (`nix-substituters`)";

    text = ''
      [`modules/den/features/nix/`](modules/den/features/nix/) defines a custom
      Den class `nix-substituters` backed by the `nixSubstituters` option
      (`attrsOf` `{ enable ? true, url, key ? null, priority ? 100 }`):

      - **`den.policies.host-substituters`** (wired in
        [`modules/den/hosts/default.nix`](modules/den/hosts/default.nix)) routes
        host-level `nix-substituters` definitions into `host.class` at
        `nixSubstituters`.
      - **`den.policies.user-substituters`** (wired in
        [`modules/den/users/default.nix`](modules/den/users/default.nix)) fires
        only for hosted users (`host ? class && home == null`) and routes their
        `nix-substituters` definitions into `host.class` (`receiver = host`) at
        `nixSubstituters`.
      - **`den.policies.home-substituters`** (wired in
        [`modules/den/homes/default.nix`](modules/den/homes/default.nix)) fires
        for standalone `den.homes` (`home != null`) and routes `nix-substituters`
        into `homeManager` at `nixSubstituters`.
      - **`den.aspects.nix`** emits enabled, priority-sorted entries into
        `nix.settings.extra-substituters` and `extra-trusted-public-keys` on
        `os`, and on `homeManager` only for standalone homes
        (`!(config.submoduleSupport.enable or false)`).
        Hosts can exclude `den.policies.user-substituters` via `excludes` to
        enforce strictly host-defined caches, while excluding
        `den.policies.host-substituters` disables host-level substituter routing
        altogether (including `nix-community`).
    '';
  };

  den = let
    substituterSubmodule = lib.types.submodule {
      options = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to enable this substituter.";
        };

        url = lib.mkOption {
          type = lib.types.str;
          description = "Substituter binary cache URL.";
        };

        key = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Optional trusted public key for this substituter.";
        };

        priority = lib.mkOption {
          type = lib.types.int;
          default = 100;
          description = "Ordering priority (lower values appear earlier).";
        };
      };
    };

    nixSubstitutersOption = lib.mkOption {
      type = lib.types.attrsOf substituterSubmodule;
      default = {};
      description = "Nix binary caches.";
    };

    mkSettings = entries: let
      enabled = lib.pipe entries [
        builtins.attrValues
        (builtins.filter (s: s.enable))
        (lib.sort (a: b: a.priority < b.priority))
      ];

      urls = lib.unique (map (s: s.url) enabled);
      keys = lib.unique (lib.filter (k: k != null) (map (s: s.key) enabled));
    in {
      connect-timeout = 5;
      fallback = true;
      tarball-ttl = 86400;

      max-jobs = "auto";
      cores = 0;

      max-substitution-jobs = 32;
      http-connections = 50;

      experimental-features = [
        "nix-command"
        "flakes"
      ];

      min-free = 128000000;
      max-free = 1000000000;

      extra-substituters = lib.mkIf (urls != []) urls;
      extra-trusted-public-keys = lib.mkIf (keys != []) keys;
    };

    mkSharedPkgs = pkgs: [
      pkgs.nix-fast-build
      pkgs.nix-eval-jobs
    ];
  in {
    classes.nix-substituters.description = "Nix binary cache substituters.";

    policies = let
      inherit (den.lib) policy;
      guard = {options, ...}: options ? nixSubstituters;
    in {
      host-substituters = {host, ...}:
        lib.optional (host ? class) (
          policy.route {
            fromClass = "nix-substituters";
            intoClass = host.class;
            path = ["nixSubstituters"];
            inherit guard;
          }
        );

      user-substituters = {
        host,
        user,
        home ? null,
        ...
      }:
        lib.optional (host ? class && user != null && home == null) (
          policy.route {
            fromClass = "nix-substituters";
            intoClass = host.class;
            path = ["nixSubstituters"];
            receiver = host;
            inherit guard;
          }
        );

      home-substituters = {home, ...}:
        lib.optional (home != null) (
          policy.route {
            fromClass = "nix-substituters";
            intoClass = "homeManager";
            path = ["nixSubstituters"];
            inherit guard;
          }
        );
    };

    aspects.nix = {
      nix-substituters.nix-community = {
        url = "https://nix-community.cachix.org";
        key = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
      };

      nixpkgs-overlays.lix = {
        overlay = final: prev: {
          inherit (prev.lixPackageSets.stable) nix-eval-jobs;

          # Override prev.nix-fast-build directly: prev.lixPackageSets uses
          # final.callPackage, so inheriting nix-fast-build from it recurses.
          nix-fast-build = prev.nix-fast-build.override {
            inherit (final) nix-eval-jobs;
          };
        };
      };

      os = {
        config,
        pkgs,
        ...
      }: {
        options.nixSubstituters = nixSubstitutersOption;

        config = {
          environment.systemPackages = mkSharedPkgs pkgs;

          nix = {
            package = pkgs.lixPackageSets.stable.lix;
            settings = mkSettings config.nixSubstituters;
          };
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
        config,
        ...
      }: let
        isStandalone = !(config.submoduleSupport.enable or false);
      in {
        options.nixSubstituters = nixSubstitutersOption;

        config = {
          home.packages = lib.mkIf isStandalone (mkSharedPkgs pkgs);

          nix = {
            package = lib.mkDefault pkgs.lixPackageSets.stable.lix;

            settings = lib.mkIf isStandalone (
              mkSettings config.nixSubstituters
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
