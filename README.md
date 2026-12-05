# nix-config

Personal NixOS, nix-darwin and Home Manager configuration built as a dendritic
flake using [`flake-parts`](https://flake.parts/),
[`import-tree`](https://github.com/vic/import-tree),
[`flake-file`](https://github.com/vic/flake-file), and
[`den`](https://den.denful.dev/).

## Structure

- [`modules/den/hosts/`](modules/den/hosts/) — machine definitions, hardware,
  and host-specific configuration
  - `<host>/users/<user>/` — per-host user overrides
- [`modules/den/users/`](modules/den/users/) — shared user definitions across
  hosts and standalone homes
- [`modules/den/homes/`](modules/den/homes/) — standalone Home Manager
  configurations
- [`modules/den/features/`](modules/den/features/) — reusable feature modules
  for hosts, users, and homes
- [`modules/checks/`](modules/checks/),
  [`modules/devshell/`](modules/devshell/),
  [`modules/pre-commit/`](modules/pre-commit/),
  [`modules/treefmt/`](modules/treefmt/) — flake checks, devshell commands, git
  hooks, and formatting

## Commands

```sh
# Enter devshell (provides `nh`, per-host/home commands, and git hooks)
nix develop

# Build or apply a host/home configuration inside the devshell
igloo test --ask
igloo switch --ask

# Regenerate flake.nix after editing any module's `flake-file.inputs`
nix run .#write-flake

# Format and run checks
nix fmt
nix flake check
```
