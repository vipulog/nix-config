{inputs, ...}: {
  readme = {
    title = "nix-config";

    text = ''
      Personal NixOS, nix-darwin, and Home Manager configuration built as a
      dendritic flake using [`flake-parts`](https://flake.parts/),
      [`import-tree`](https://github.com/vic/import-tree),
      [`flake-file`](https://github.com/vic/flake-file), and
      [`den`](https://den.denful.dev/).
    '';

    sections.structure = {
      title = "Repository Structure";

      text = ''
        `import-tree` auto-imports every `.nix` file under [`modules/`](modules/)
        unless a path segment starts with `_` (opting non-`flake-parts` Nix files
        out of auto-import so they are only loaded when explicitly imported).
        Non-`.nix` files (such as `res/` assets) are ignored by `import-tree`.

        Modules declare their own `flake-file.inputs` locally rather than
        editing [`flake.nix`](flake.nix) directly, and architectural modules
        contribute sections or subsections to `readme` (validated against
        `readmeLayout` and rendered by
        [`modules/files/default.nix`](modules/files/default.nix)).

        - [`modules/default.nix`](modules/default.nix) — root `flake-parts` wiring
          (`flake-file`, `den`) and core inputs
        - [`modules/lib.nix`](modules/lib.nix) — declares `flake.lib` for pure
          shared data across modules
        - [`modules/den/`](modules/den/) — Den entity schemas, hosts, users,
          homes, and aspects:
          - `default.nix` — global `den.default.includes` shared across entities
          - `hosts/` — host schema policy wiring (`default.nix`) and option
            extensions (`channel.nix`, `deploy.nix`), plus per-host definitions
            (`<host>/`), including `<host>/users/default.nix` (`provides.to-users`)
            and `<host>/users/<user>/` (`"<user>@<host>"`)
          - `users/` — user schema policy wiring (`default.nix`) and shared user
            aspects (`<user>/`)
          - `homes/` — standalone Home Manager schema policy wiring
            (`default.nix`) and target declarations (`<name>/`, keyed by `<user>`
            or `"<user>@<host>"`)
          - `features/` — reusable cross-class Den aspects
        - [`modules/checks/`](modules/checks/),
          [`modules/deploy/`](modules/deploy/),
          [`modules/devshell/`](modules/devshell/),
          [`modules/files/`](modules/files/),
          [`modules/pre-commit/`](modules/pre-commit/),
          [`modules/treefmt/`](modules/treefmt/) — flake checks, `deploy-rs`
          outputs, devshell, generated repo files, git hooks, and formatting
      '';
    };
  };

  imports = [
    inputs.flake-file.flakeModules.dendritic
    inputs.den.flakeModules.dendritic
  ];

  # other inputs may be defined at a module using them.
  flake-file.inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";
    den.url = "github:denful/den";
    flake-file.url = "github:vic/flake-file";

    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.05";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin-stable = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager-stable = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
}
