{
  lib,
  self,
  ...
}: {
  readme.sections.development.sections.checks = {
    title = "Checks";

    text = ''
      `nix flake check` evaluates and builds five checks under `checks.<system>`:

      - **`eval-targets`** ([`modules/checks/`](modules/checks/)) — forces Nix
        evaluation (`drvPath` with discarded string context) of every
        OS-family-matching (`isLinux` / `isDarwin`) `nixosConfigurations`,
        `darwinConfigurations`, and `homeConfigurations` target without
        building them (so `x86_64-linux` evaluates `aarch64-linux` hosts too,
        while Darwin hosts are checked on Darwin).
      - **`check-flake-file`** ([`modules/default.nix`](modules/default.nix)) —
        verifies [`flake.nix`](flake.nix) matches `flake-file` declarations.
      - **`files:README.md`** ([`modules/files/`](modules/files/)) — verifies
        [`README.md`](README.md) matches the rendered `readme` configuration.
      - **`pre-commit`** ([`modules/pre-commit/`](modules/pre-commit/)) — runs
        `git-hooks-nix` checks (`statix`, `treefmt`, `detect-private-keys`, and
        file hygiene hooks).
      - **`treefmt`** ([`modules/treefmt/`](modules/treefmt/)) — checks
        formatting and linting with `alejandra`, `deadnix`, `shellcheck`, and
        `shfmt` (excluding [`flake.nix`](flake.nix)).
    '';
  };

  perSystem = {pkgs, ...}: let
    inherit (pkgs.stdenv.hostPlatform) isLinux isDarwin;

    # Force full evaluation of a derivation without adding a build dependency.
    evalDrv = drv: builtins.unsafeDiscardStringContext drv.drvPath;

    nixosTargets = lib.optionalAttrs isLinux (
      lib.mapAttrs (_: cfg: evalDrv cfg.config.system.build.toplevel)
      (self.nixosConfigurations or {})
    );

    darwinTargets = lib.optionalAttrs isDarwin (
      lib.mapAttrs (_: cfg: evalDrv cfg.config.system.build.toplevel)
      (self.darwinConfigurations or {})
    );

    homeTargets = lib.pipe (self.homeConfigurations or {}) [
      (lib.filterAttrs (_: cfg:
        (isLinux && cfg.pkgs.stdenv.hostPlatform.isLinux)
        || (isDarwin && cfg.pkgs.stdenv.hostPlatform.isDarwin)))
      (lib.mapAttrs (_: cfg: evalDrv cfg.activationPackage))
    ];

    evaluatedTargets = {
      nixos = nixosTargets;
      darwin = darwinTargets;
      homes = homeTargets;
    };
  in {
    checks.eval-targets =
      pkgs.writeText
      "eval-targets.json"
      (builtins.toJSON evaluatedTargets);
  };
}
