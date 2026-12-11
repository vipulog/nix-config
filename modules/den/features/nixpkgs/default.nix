{
  den,
  inputs,
  lib,
  ...
}: {
  readme.sections.den.sections.nixpkgs-overlays = {
    title = "Overlay Collection & Pipes (`nixpkgs-overlays`)";

    text = ''
      [`modules/den/features/nixpkgs/`](modules/den/features/nixpkgs/) declares
      `den.quirks.nixpkgs-overlays` so any aspect can emit `{ name, overlay }`
      entries (or overlay functions) under `nixpkgs-overlays` (for example
      `pkgs.stable` / `pkgs.unstable` from `nixpkgs`, or
      `inputs.nur.overlays.default` from `nur`).

      - **`den.aspects.nixpkgs`** applies deduplicated `nixpkgs-overlays` on
        `os`, and on `homeManager` whenever
        `!(osConfig.home-manager.useGlobalPkgs or false)` (covering standalone
        homes and any host that disables `useGlobalPkgs`). Named
        `{ name, overlay }` entries deduplicate by `name` with **first-wins**
        semantics (later entries with the same `name` are silently ignored),
        while bare overlay functions are always appended in order without
        deduplication.
      - **`den.policies.user-overlays-to-host`** (wired in
        [`modules/den/users/default.nix`](modules/den/users/default.nix)) matches
        hosted users (`host ? class && home == null`) and exposes their
        `nixpkgs-overlays` up to the host via `policy.pipe.expose`.

      This keeps overlays declared in user or feature aspects working even when
      a host uses `home-manager.useGlobalPkgs = true` (the default in
      `den.aspects.home-manager`) and Home Manager ignores `nixpkgs.overlays`.
    '';
  };

  den = {
    quirks.nixpkgs-overlays = {
      description = "nixpkgs overlays collected from aspects.";
    };

    policies.user-overlays-to-host = {
      host ? null,
      home ? null,
      ...
    }: let
      isHostUser = host ? class && home == null;
    in
      lib.optional isHostUser (
        den.lib.policy.pipe.from "nixpkgs-overlays" [
          den.lib.policy.pipe.expose
        ]
      );

    aspects.nixpkgs = let
      sharedConfig = {
        problems.handlers."gtk+".broken = "warn";
      };

      unstableConfig = sharedConfig;
      stableConfig = sharedConfig // {rewriteURL = url: url;};

      dedupOverlays = entries: let
        isNamed = item:
          builtins.isAttrs item && item ? name && item ? overlay;

        step = acc: item:
          if !(isNamed item)
          then acc // {overlays = acc.overlays ++ [item];}
          else if acc.seen ? ${item.name}
          then acc
          else {
            seen = acc.seen // {${item.name} = true;};
            overlays = acc.overlays ++ [item.overlay];
          };

        collect = builtins.foldl' step {
          seen = {};
          overlays = [];
        };
      in
        lib.pipe entries [
          collect
          (acc: acc.overlays)
        ];
    in {
      os = {nixpkgs-overlays, ...}: {
        nixpkgs = {
          config = sharedConfig;
          overlays = dedupOverlays nixpkgs-overlays;
        };
      };

      homeManager = {
        lib,
        osConfig ? null,
        nixpkgs-overlays,
        ...
      }: let
        useHostPkgs = osConfig.home-manager.useGlobalPkgs or false;
      in {
        config = lib.mkIf (!useHostPkgs) {
          nixpkgs = {
            config = sharedConfig;
            overlays = dedupOverlays nixpkgs-overlays;
          };
        };
      };

      nixpkgs-overlays = _: [
        {
          name = "stable";
          overlay = final: _prev: {
            stable = import inputs.nixpkgs-stable {
              inherit (final.stdenv.hostPlatform) system;
              config = stableConfig;
            };
          };
        }

        {
          name = "unstable";
          overlay = final: _prev: {
            unstable = import inputs.nixpkgs {
              inherit (final.stdenv.hostPlatform) system;
              config = unstableConfig;
            };
          };
        }
      ];
    };
  };
}
