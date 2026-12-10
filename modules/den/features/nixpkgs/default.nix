{
  den,
  inputs,
  ...
}: {
  readme.sections.den.sections.nixpkgs-overlays = {
    order = 500;
    title = "Overlay Collection & Pipes (`nixpkgs-overlays`)";

    text = ''
      [`modules/den/features/nixpkgs/`](modules/den/features/nixpkgs/) declares
      `den.quirks.nixpkgs-overlays` so any aspect can emit overlay lists under
      `nixpkgs-overlays` (for example `pkgs.stable` / `pkgs.unstable` from
      `nixpkgs`, or `inputs.nur.overlays.default` from `nur`).

      - **`den.aspects.nixpkgs`** applies deduplicated `nixpkgs-overlays` on
        `os`, and on `homeManager` whenever
        `!(osConfig.home-manager.useGlobalPkgs or false)` (covering standalone
        homes and any host that disables `useGlobalPkgs`).
      - **`den.policies.hm-overlays-to-host`** (wired in
        [`modules/den/users/default.nix`](modules/den/users/default.nix)) matches
        hosted Home Manager users (`host ? class && home == null` and
        `"homeManager"` in `user.classes`) and exposes their `nixpkgs-overlays`
        up to the host via `policy.pipe.expose`.

      This keeps overlays declared in user or feature aspects working even when
      a host uses `home-manager.useGlobalPkgs = true` (the default in
      `den.aspects.home-manager`) and Home Manager ignores `nixpkgs.overlays`.
    '';
  };

  den = {
    quirks.nixpkgs-overlays = {
      description = "nixpkgs overlays collected from aspects.";
    };

    policies.hm-overlays-to-host = {
      host ? null,
      home ? null,
      user,
      lib,
      ...
    }: let
      isHostUser = host ? class && home == null;
      hasHm = lib.elem "homeManager" (user.classes or []);
    in
      lib.optionals (isHostUser && hasHm) [
        (den.lib.policy.pipe.from "nixpkgs-overlays" [
          den.lib.policy.pipe.expose
        ])
      ];

    aspects.nixpkgs = let
      sharedConfig = {
        problems.handlers."gtk+".broken = "warn";
      };

      unstableConfig = sharedConfig;
      stableConfig = sharedConfig // {rewriteURL = url: url;};
    in {
      os = {
        lib,
        nixpkgs-overlays,
        ...
      }: {
        nixpkgs = {
          config = sharedConfig;
          overlays = lib.unique nixpkgs-overlays;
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
            overlays = lib.unique nixpkgs-overlays;
          };
        };
      };

      nixpkgs-overlays = _: [
        (final: _prev: {
          stable = import inputs.nixpkgs-stable {
            inherit (final.stdenv.hostPlatform) system;
            config = stableConfig;
          };
        })

        (final: _prev: {
          unstable = import inputs.nixpkgs {
            inherit (final.stdenv.hostPlatform) system;
            config = unstableConfig;
          };
        })
      ];
    };
  };
}
