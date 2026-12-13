{
  den,
  inputs,
  lib,
  ...
}: {
  readme.sections.den.sections.nixpkgs-overlays = {
    title = "Overlay Collection & Routing (`nixpkgs-overlays`)";

    text = ''
      [`modules/den/features/nixpkgs/`](modules/den/features/nixpkgs/) defines a
      custom Den class `nixpkgs-overlays` backed by the `nixpkgsOverlays` option
      (`attrsOf` `{ enable ? true, overlay, priority ? 100 }`), providing
      `pkgs.stable` / `pkgs.unstable` from `nixpkgs` and allowing features such
      as `nur` to contribute named overlays:

      - **`den.policies.host-overlays`** (wired in
        [`modules/den/hosts/default.nix`](modules/den/hosts/default.nix)) routes
        host-level `nixpkgs-overlays` definitions into `host.class` at
        `nixpkgsOverlays`.
      - **`den.policies.user-host-overlays`** (wired in
        [`modules/den/users/default.nix`](modules/den/users/default.nix)) fires
        only for hosted users (`host ? class && home == null`) and routes their
        `nixpkgs-overlays` definitions into `host.class` (`receiver = host`) at
        `nixpkgsUserOverlays.<user>`.
      - **`den.policies.user-home-overlays`** (wired in
        [`modules/den/users/default.nix`](modules/den/users/default.nix)) fires
        for hosted users with `"homeManager"` in `user.classes`
        (`host ? class && home == null`) and routes their `nixpkgs-overlays`
        definitions into `homeManager` at `nixpkgsOverlays`.
      - **`den.policies.home-overlays`** (wired in
        [`modules/den/homes/default.nix`](modules/den/homes/default.nix)) fires
        for standalone `den.homes` (`home != null`) and routes `nixpkgs-overlays`
        into `homeManager` at `nixpkgsOverlays`.
      - **`den.aspects.nixpkgs`** applies enabled, priority-sorted overlays on
        `os`, and on `homeManager` for standalone homes and nested homes that
        disable `useGlobalPkgs`
        (`!((config.submoduleSupport.enable or false) && (osConfig.home-manager.useGlobalPkgs or false))`).
        Hosts can exclude `den.policies.user-host-overlays` via `excludes` to
        enforce strictly host-defined overlays on `os` (while keeping
        `user-home-overlays` working when `useGlobalPkgs` is disabled), whereas
        excluding `den.policies.host-overlays` disables host-level overlay
        routing altogether (including `pkgs.stable`, `pkgs.unstable`, and `lix`).
    '';
  };

  den = let
    sharedConfig = {
      problems.handlers."gtk+".broken = "warn";
    };

    unstableConfig = sharedConfig;
    stableConfig = sharedConfig // {rewriteURL = url: url;};

    overlayType = lib.mkOptionType {
      name = "nixpkgs-overlay";
      description = "A nixpkgs overlay function.";
      check = builtins.isFunction;
      merge = lib.mergeOneOption;
    };

    overlaySubmodule = lib.types.submodule {
      options = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to enable this overlay.";
        };

        overlay = lib.mkOption {
          type = overlayType;
          description = "Nixpkgs overlay function.";
        };

        priority = lib.mkOption {
          type = lib.types.int;
          default = 100;
          description = "Ordering priority (lower values are applied earlier).";
        };
      };
    };

    overlaysAttrsType = lib.types.attrsOf overlaySubmodule;

    nixpkgsOverlaysOption = lib.mkOption {
      type = overlaysAttrsType;
      default = {};
      description = "nixpkgs overlays.";
    };

    nixpkgsUserOverlaysOption = lib.mkOption {
      type = lib.types.attrsOf overlaysAttrsType;
      default = {};
      description = "User-scoped nixpkgs overlays routed to the host.";
    };

    collectOverlays = overlaySets:
      lib.pipe overlaySets [
        (lib.concatMap builtins.attrValues)
        (builtins.filter (o: o.enable))
        (lib.sort (a: b: a.priority < b.priority))
        (map (o: o.overlay))
      ];
  in {
    classes.nixpkgs-overlays.description = "nixpkgs overlays.";

    policies = let
      inherit (den.lib) policy;
      guard = {options, ...}: options ? nixpkgsOverlays;
      userHostGuard = {options, ...}: options ? nixpkgsUserOverlays;

      hmRoute = policy.route {
        fromClass = "nixpkgs-overlays";
        intoClass = "homeManager";
        path = ["nixpkgsOverlays"];
        inherit guard;
      };
    in {
      host-overlays = {host, ...}:
        lib.optional (host ? class) (
          policy.route {
            fromClass = "nixpkgs-overlays";
            intoClass = host.class;
            path = ["nixpkgsOverlays"];
            inherit guard;
          }
        );

      user-host-overlays = {
        host,
        user,
        home ? null,
        ...
      }:
        lib.optional (host ? class && home == null) (
          policy.route {
            fromClass = "nixpkgs-overlays";
            intoClass = host.class;
            path = ["nixpkgsUserOverlays" user.name];
            receiver = host;
            guard = userHostGuard;
          }
        );

      user-home-overlays = {
        host,
        user,
        home ? null,
        ...
      }:
        lib.optional (
          host ? class
          && home == null
          && builtins.elem
          "homeManager"
          (user.classes or [])
        )
        hmRoute;

      home-overlays = {home, ...}:
        lib.optional (home != null) hmRoute;
    };

    aspects.nixpkgs = {
      nixpkgs-overlays = {
        stable = {
          overlay = final: _prev: {
            stable = import inputs.nixpkgs-stable {
              inherit (final.stdenv.hostPlatform) system;
              config = stableConfig;
            };
          };
        };

        unstable = {
          overlay = final: _prev: {
            unstable = import inputs.nixpkgs {
              inherit (final.stdenv.hostPlatform) system;
              config = unstableConfig;
            };
          };
        };
      };

      os = {config, ...}: let
        overlays = collectOverlays (
          lib.concatLists [
            [config.nixpkgsOverlays]
            (lib.attrValues config.nixpkgsUserOverlays)
          ]
        );
      in {
        options = {
          nixpkgsOverlays = nixpkgsOverlaysOption;
          nixpkgsUserOverlays = nixpkgsUserOverlaysOption;
        };

        config.nixpkgs = {
          config = sharedConfig;
          overlays = lib.mkIf (overlays != []) overlays;
        };
      };

      homeManager = {
        lib,
        config,
        osConfig ? null,
        ...
      }: let
        useHostPkgs =
          (config.submoduleSupport.enable or false)
          && (osConfig.home-manager.useGlobalPkgs or false);

        overlays = collectOverlays [config.nixpkgsOverlays];
      in {
        options.nixpkgsOverlays = nixpkgsOverlaysOption;

        config = lib.mkIf (!useHostPkgs) {
          nixpkgs = {
            config = sharedConfig;
            overlays = lib.mkIf (overlays != []) overlays;
          };
        };
      };
    };
  };
}
