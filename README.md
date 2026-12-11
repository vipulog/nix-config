# nix-config

Personal NixOS, nix-darwin, and Home Manager configuration built as a
dendritic flake using [`flake-parts`](https://flake.parts/),
[`import-tree`](https://github.com/vic/import-tree),
[`flake-file`](https://github.com/vic/flake-file), and
[`den`](https://den.denful.dev/).

## Repository Structure

`import-tree` auto-imports every `.nix` file under [`modules/`](modules/)
unless a path segment starts with `_` (opting non-`flake-parts` Nix files
out of auto-import so they are only loaded when explicitly imported).
Non-`.nix` files (such as `res/` assets) are ignored by `import-tree`.

Each module declares its own `flake-file.inputs` locally rather than
editing [`flake.nix`](flake.nix) directly, and contributes its own
section or subsection to `readme` (rendered by
[`modules/files/default.nix`](modules/files/default.nix)).

- [`modules/default.nix`](modules/default.nix) — root `flake-parts` wiring
  (`flake-file`, `den`) and core inputs
- [`modules/lib.nix`](modules/lib.nix) — declares `flake.lib` for pure
  shared data across modules
- [`modules/den/`](modules/den/) — Den entity schemas, hosts, users,
  homes, and aspects:
  - `default.nix` — global `den.default.includes` shared across entities
  - `hosts/` — host schema extensions (`default.nix`, `channel.nix`) and
    per-host definitions (`<host>/`), including `<host>/users/default.nix`
    (`provides.to-users`) and `<host>/users/<user>/` (`"<user>@<host>"`)
  - `users/` — user schema extensions (`default.nix`) and shared user
    aspects (`<user>/`)
  - `homes/` — standalone Home Manager schema (`default.nix`) and target
    declarations (`<user>/`)
  - `features/` — reusable cross-class Den aspects
- [`modules/checks/`](modules/checks/),
  [`modules/devshell/`](modules/devshell/),
  [`modules/files/`](modules/files/),
  [`modules/pre-commit/`](modules/pre-commit/),
  [`modules/treefmt/`](modules/treefmt/) — flake checks, devshell,
  generated repo files, git hooks, and formatting

## Den Architecture

This configuration uses [`den`](https://den.denful.dev/) as a
context-driven aspect pipeline: entities declare what exists, aspects
declare per-class configuration, and policies route modules and quirks
across scopes.

### Entities & Aspect Composition

- **Hosts (`den.hosts.<system>.<host>`)** declare OS targets (`nixos`
  or `darwin` inferred from `system`) and their attached
  `users.<user>.classes`. Resolving a host evaluates
  `den.aspects.<host>` and fans out to each declared user.
- **Hosted users (`host.users.<user>`)** compose both
  `den.aspects."<user>@<host>"` and `den.aspects.<user>` whenever both
  are defined, alongside host-to-user provisions from
  `den.aspects.<host>.provides.to-users`.
- **Standalone homes (`den.homes.<system>.<name>`)** resolve
  `den.aspects.<user>` with `host = null` when keyed by `<user>`. When
  keyed by `<user>@<host>`, Den composes `den.aspects."<user>@<host>"`
  and `den.aspects.<user>`, binding `host` to the matching declared
  host or to a synthetic classless `{ name, system }` record (leaving
  `host ? class` false so host-OS policies stay inert).
- **Global defaults (`den.default.includes`)** in
  [`modules/den/default.nix`](modules/den/default.nix) apply to every
  `host`, `user`, and `home` entity.

### Class Routing & Boundaries

- **Strict user-to-host boundary**:
  `den.migrations.user-host-content.acknowledged` is enabled,
  disabling Den's transition defaults that forward user-placed
  host-class config (`os`, `nixos`, `darwin`) to hosts. User aspects
  only reach the host through explicit policies (such as
  `persist-user` and `user-overlays-to-host`).
- **Built-in class routing**: `os` forwards to `host.class` (`nixos`
  or `darwin`), `user` forwards to `users.users.<user>`, and
  `homeManager` forwards to `home-manager.users.<user>` when
  `"homeManager"` is in `user.classes`. Repo-specific cross-scope
  flows use custom classes (`persist-host`, `persist-user`) or quirks
  (`nixpkgs-overlays`).
- **Context vs module arguments**: aspect functions accepting Den
  context (`host`, `user`, `home`) run in Den's pipeline before module
  evaluation, whereas class functions (`config`, `pkgs`, `lib`,
  `osConfig`) are standard NixOS or Home Manager modules.
- **Inclusion over toggles**: feature presence is controlled by
  `includes` rather than per-feature `enable` flags.

### Per-Host Channels

[`modules/den/hosts/channel.nix`](modules/den/hosts/channel.nix) extends
`den.schema.host` with a `channel` option (`"unstable"` default, or
`"stable"`). Setting `channel` on a host atomically switches both
`instantiate` (`nixosSystem` / `darwinSystem`) and `home-manager.module`
to the matching nixpkgs, nix-darwin, and home-manager inputs via
`lib.mkDefault`.

### Ephemeral Persistence (`persist-host` & `persist-user`)

[`modules/den/features/ephemeral-host/`](modules/den/features/ephemeral-host/)
defines two custom Den classes — `persist-host` and `persist-user` —
backed by `inputs.preservation` (`preservation.preserveAt.<persistMp>`):

- **`den.policies.persist-host`** (wired in
  [`modules/den/hosts/default.nix`](modules/den/hosts/default.nix)) routes
  `persist-host` definitions into `host.class` at
  `ephemeralHost.persistHost`.
- **`den.policies.persist-user`** (wired in
  [`modules/den/users/default.nix`](modules/den/users/default.nix)) fires
  only for hosted users (`host ? class && home == null`) and routes
  `persist-user` definitions into `host.class` (`receiver = host`) at
  `ephemeralHost.persistUser.<user>`. Standalone `den.homes` skip this
  policy.
- **Non-ephemeral guard**: both policies guard with
  `options ? ephemeralHost`, so features can declare `persist-host` and
  `persist-user` entries unconditionally without breaking non-ephemeral
  hosts.

### Overlay Collection & Pipes (`nixpkgs-overlays`)

[`modules/den/features/nixpkgs/`](modules/den/features/nixpkgs/) declares
`den.quirks.nixpkgs-overlays` so any aspect can emit `{ name, overlay }`
entries (or overlay functions) under `nixpkgs-overlays` (for example
`pkgs.stable` / `pkgs.unstable` from `nixpkgs`, or
`inputs.nur.overlays.default` from `nur`).

- **`den.aspects.nixpkgs`** applies deduplicated `nixpkgs-overlays` (by
  `name` for named entries) on `os`, and on `homeManager` whenever
  `!(osConfig.home-manager.useGlobalPkgs or false)` (covering standalone
  homes and any host that disables `useGlobalPkgs`).
- **`den.policies.user-overlays-to-host`** (wired in
  [`modules/den/users/default.nix`](modules/den/users/default.nix)) matches
  hosted users (`host ? class && home == null`) and exposes their
  `nixpkgs-overlays` up to the host via `policy.pipe.expose`.

This keeps overlays declared in user or feature aspects working even when
a host uses `home-manager.useGlobalPkgs = true` (the default in
`den.aspects.home-manager`) and Home Manager ignores `nixpkgs.overlays`.

### Substituter Collection & Pipes (`nix-substituters`)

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

### Secrets & SSH Age Keys

- [`modules/den/features/sops/`](modules/den/features/sops/) wires
  `sops-nix` for NixOS, nix-darwin, and Home Manager. NixOS relies on
  `sops-nix`'s built-in `services.openssh.hostKeys` discovery for
  `sops.age.sshKeyPaths`, Darwin filters `/run/secrets*` paths out of
  `services.openssh.hostKeys`, and Home Manager derives
  `sops.age.sshKeyPaths` from `programs.ssh.settings` `IdentityFile`
  entries.
- [`modules/den/features/personal/secrets.nix`](modules/den/features/personal/secrets.nix)
  defaults `sops.defaultSopsFile` inside
  `inputs.my-secrets/secrets/sops/` by scope — `<host>.yaml` for hosts,
  `<user>_<host>.yaml` for hosted Home Manager users, or `<user>.yaml`
  for standalone homes — and exposes `personalSecrets.sharedSopsFile`
  (`shared.yaml`).

### Personal Data Catalog

[`modules/den/features/personal/data/`](modules/den/features/personal/data/)
centralizes directory definitions (`personalData.datasets`) and shared
ignore vocabularies (`personalData.excludeGroups`) once across `os` and
`homeManager`, so storage, persistence, sync, and backup derive from a
single source of truth:

- **Root & ownership**: `personalData.rootDir` defaults to
  `home.homeDirectory` on Home Manager and is set explicitly on hosts;
  NixOS hosts automatically create each dataset's declared `posixGroup`.
- **Automatic persistence**: each scope's `personalData` drives its own
  persistence when `persist = true` — `os` emits to `persist-host` (when
  `rootDir` is set), and hosted `homeManager` emits home-relative paths to
  `persist-user` (when `rootDir` is at or inside `home.homeDirectory`).
- **Sync & backup**: `personal.data.sync` compiles Syncthing hub/peer
  topologies and `.stignore` patterns from `personalData`, while
  `personal.data.backup` compiles Restic backup paths and exclusion rules
  from the same datasets and `excludeGroups`.

## Development & Workflow

### Checks

[`modules/checks/`](modules/checks/) defines `checks.<system>.eval-targets`,
which forces Nix evaluation (`drvPath` with discarded string context) of
every platform-matching `nixosConfigurations`, `darwinConfigurations`, and
`homeConfigurations` target without building them.

### Commands

Inside the devshell (`nix develop`), `den.lib.nh.denShell` exposes
per-target `nh` wrapper commands (`<target> test --ask`,
`<target> switch --ask`), along with formatters and git hooks.

```sh
# Enter devshell
nix develop

# Regenerate flake.nix and README.md
nix run .#write-flake
nix run .#write-files

# Format and run checks
nix fmt
nix flake check
```
