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

## Den Architecture

This configuration uses [`den`](https://den.denful.dev/) as a
context-driven aspect pipeline: entities declare what exists, aspects
declare per-class configuration, and policies route modules and attributes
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
  keyed by `"<user>@<host>"`, Den composes `den.aspects."<user>@<host>"`
  and `den.aspects.<user>`, binding `host` to the matching host
  declared under `den.hosts.<system>.<host>` (wiring `osConfig`, while
  `home != null` keeps user-to-host deliveries inert) or, if none is
  declared on that `system`, to a synthetic classless `{ name, system }`
  record (leaving `host ? class` false).
- **Global defaults (`den.default.includes`)** in
  [`modules/den/default.nix`](modules/den/default.nix) apply to every
  `host`, `user`, and `home` entity.

### Class Routing & Boundaries

- **Strict user-to-host boundary**:
  `den.migrations.user-host-content.acknowledged` is enabled (and
  neither `den.batteries.user-aspects` nor
  `den.batteries.mutual-provider` is included), disabling Den's
  transition defaults so user-placed host-class config (`os`, `nixos`,
  `darwin`) and `provides.to-hosts` / `provides.<host>` stay inert
  rather than forwarding to hosts. User aspects only reach the host
  through Den's built-in user-to-host channels (e.g., `user` via
  `user-to-host`, `homeManager`, `define-user`, `primary-user`,
  `user-shell`, and `unfree`) or explicit `receiver = host` repo
  policies (`user-persist`, `user-substituters`, and
  `user-host-overlays`).
- **Built-in class routing**: `os` forwards to `host.class` (`nixos`
  or `darwin`), `user` forwards to `users.users.<user>`, and
  `homeManager` forwards to `home-manager.users.<user>` when
  `"homeManager"` is in `user.classes`. Repo-specific cross-scope
  flows use custom classes (`persist-host`, `persist-user`,
  `nix-substituters`, `nixpkgs-overlays`) and Den attributes
  (`identities`, `syncthingPeers`).
- **Context vs module arguments**: aspect functions accepting Den
  context (`host`, `user`, `home`) run in Den's pipeline before module
  evaluation, whereas class functions (`config`, `pkgs`, `lib`,
  `osConfig`, `options`) are NixOS, nix-darwin, Home Manager, or
  custom-class modules (which Den also wraps to accept context such as
  `host`, `user`, `home` and Den attributes such as `identities` and
  `syncthingPeers`).
- **Inclusion over toggles**: feature presence is controlled by
  `includes` rather than per-feature `enable` flags.

### Per-Host Channels

[`modules/den/hosts/channel.nix`](modules/den/hosts/channel.nix) extends
`den.schema.host` with a `channel` option (`"unstable"` default, or
`"stable"`). Setting `channel` on a host atomically switches both
`instantiate` (`nixosSystem` / `darwinSystem`) and `home-manager.module`
to the matching nixpkgs, nix-darwin, and home-manager inputs via
`lib.mkDefault`. Standalone `den.homes` targets do not read `channel`
and always use the default (`unstable`) `nixpkgs` and `home-manager`
inputs.

### Remote Deployments (`deploy-rs`)

[`modules/den/hosts/deploy.nix`](modules/den/hosts/deploy.nix) extends
`den.schema.host` with a `deploy` submodule (`enable ? false`,
`hostname ? config.hostName`, `sshUser ? "root"`, `user ? "root"`,
`remoteBuild ? true`, plus optional rollback, SSH, timeout, group, and
`extraConfig` overrides).

[`modules/deploy/default.nix`](modules/deploy/default.nix) collects every
host with `deploy.enable = true` into `flake.deploy.nodes.<host>` (such
as `glacier`) and applies `inputs.deploy-rs.overlays.default` with the
`deploy-rs` package replaced by `pkgs.deploy-rs` from `nixpkgs` (keeping
the flake's `deploy-rs.lib` while avoiding compiling Rust from source).
Matching nodes for the current `system` also expose `deploy-schema` and
`deploy-activate` under `checks.<system>`.

### Ephemeral Persistence (`persist-host` & `persist-user`)

[`modules/den/features/ephemeral-host/`](modules/den/features/ephemeral-host/)
defines two custom Den classes — `persist-host` and `persist-user` —
backed by `inputs.preservation` (`preservation.preserveAt.<persistMp>`):

- **`den.policies.host-persist`** (wired in
  [`modules/den/hosts/default.nix`](modules/den/hosts/default.nix)) routes
  `persist-host` definitions into `host.class` at
  `ephemeralHost.persistHost`.
- **`den.policies.user-persist`** (wired in
  [`modules/den/users/default.nix`](modules/den/users/default.nix)) fires
  only for hosted users (`host ? class && home == null`) and routes
  `persist-user` definitions into `host.class` (`receiver = host`) at
  `ephemeralHost.persistUser.<user>`. Standalone `den.homes` skip this
  policy.
- **Non-ephemeral guard**: both policies guard with
  `options ? ephemeralHost`, so features can declare `persist-host` and
  `persist-user` entries unconditionally without breaking non-ephemeral
  hosts.

### Overlay Collection & Routing (`nixpkgs-overlays`)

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

### Substituter Collection & Routing (`nix-substituters`)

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

### Entity Identities (`identities`)

[`modules/den/features/identities/`](modules/den/features/identities/)
declares the `identities` typed Den attribute for sharing public entity
metadata (such as SSH public keys) across scopes without cross-host path
imports:

- **`den.policies.identities`** (wired in
  [`modules/den/default.nix`](modules/den/default.nix)) runs for every
  declared host, hosted user, and standalone `den.homes` target,
  collecting `identities` across all declared hosts, hosted users, and
  standalone `den.homes` targets via `pipe.collectAll` (deduplicated with
  `lib.unique`).

### Syncthing Peers (`syncthingPeers`)

[`modules/den/features/syncthing/`](modules/den/features/syncthing/)
declares the `syncthingPeers` typed Den attribute for sharing Syncthing
device declarations (`{ name, id }`) across fleets without coupling to
`personalSync`:

- **`den.policies.syncthing-peers`** (wired in
  [`modules/den/default.nix`](modules/den/default.nix)) runs for every
  declared host, hosted user, and standalone `den.homes` target,
  collecting `syncthingPeers` via `pipe.collectAll` (deduplicated with
  `lib.unique`).
- **Emitter scope & naming**: host-level Syncthing emits
  `{ inherit (host) name; id = "..."; }` from `{ host, ... }`, hosted
  users emit `{ name = "${user.name}@${host.name}"; id = "..."; }`
  from `{ host, user, ... }`, and standalone `den.homes` emit
  `{ name = home.name; id = "..."; }` from `{ home, ... }`.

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
  `<user>_<host>.yaml` for Home Manager scopes with `host` in context
  (hosted users and `"<user>@<host>"` standalone homes), or `<user>.yaml`
  for hostless standalone homes (`host = null`) — and exposes
  `personalSecrets.sharedSopsFile` (`shared.yaml`).
- **Prerequisites (`my-secrets` & SSH keys)**: hosts and users that
  include `den.aspects.personal.secrets` (such as `igloo`, `tux@igloo`,
  and `glacier`; omitted by `frost` and standalone `den.homes.tux`)
  require the external `inputs.my-secrets` flake
  (`github:vipulog/nix-secrets/main`) to provide the corresponding
  `secrets/sops/*.yaml` files encrypted for the target's age recipient.
  At activation time, `sops-nix` expects the matching SSH ed25519 private
  key to already be present at the discovered path (`/etc/ssh/host_<host>`
  from `den.aspects.sshd` on hosts, or `~/.ssh/id_<user>_<host>` when
  `host` is in context / `~/.ssh/id_<user>` when `host = null` from
  `den.aspects.ssh` on Home Manager) and enrolled as an age recipient in
  `my-secrets`.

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
- **Sync & backup**: `personal.data.sync` reads Nix device IDs from
  `syncthingPeers` (filtered by `personalSync.peers`), keeps non-Nix peers
  and per-device dataset/exclude rules in `personalSync.devices`, and
  compiles Syncthing hub/peer topologies and `.stignore` patterns from
  `personalData`; `personal.data.backup` compiles Restic backup paths and
  exclusion rules from the same datasets and `excludeGroups`.

### Adding a Host, User, or Feature

Ensure new `.nix` files are tracked by VCS (e.g., via `git add` or
`jj`) before running Nix commands so flake evaluation includes them.

- **Add a host**:
  1. Create `modules/den/hosts/<host>/default.nix` declaring
     `den.hosts.<system>.<host>` (setting `channel` to `"unstable"` or
     `"stable"` and `users.<user>.classes`) and `den.aspects.<host>`
     (`includes` and `system.stateVersion` under `nixos` / `darwin`).
  2. Optionally create `modules/den/hosts/<host>/hardware.nix`
     defining `den.aspects.<host>.hardware` (`nixos` or `darwin`) and
     include it in `den.aspects.<host>.includes`.
  3. Optionally add `modules/den/hosts/<host>/users/default.nix`
     (`den.aspects.<host>.provides.to-users`) and
     `modules/den/hosts/<host>/users/<user>/default.nix`
     (`den.aspects."<user>@<host>"`, e.g., with
     `den.batteries.primary-user`, and `home.stateVersion` when using
     Home Manager).
  4. If the host includes `den.aspects.personal.secrets` (or
     `den.aspects.personal.data.backup`, which includes it and
     requires its B2/Restic secrets), also include `den.aspects.sshd`
     (or configure `services.openssh.hostKeys` /
     `sops.age.sshKeyPaths`), add `<host>.yaml` (and
     `<user>_<host>.yaml` if applicable) to
     `inputs.my-secrets/secrets/sops/`, and enroll its SSH host key.
     If it includes `den.aspects.personal.data.sync`, emit
     `syncthingPeers` (`{ name, id }`) on the host or `"<user>@<host>"`
     aspect and add the device name to `personalSync.peers` (along
     with non-Nix peers in `personalSync.devices`) in
     [`modules/den/features/personal/data/sync/default.nix`](modules/den/features/personal/data/sync/default.nix).
  5. Track new files in VCS and run `nix flake check` (note that
     `eval-targets` checks Linux targets on Linux and Darwin targets
     on Darwin).
- **Add a user or standalone home**:
  1. Create `modules/den/users/<user>/default.nix` defining
     `den.aspects.<user>` with `den.batteries.define-user`,
     `(den.batteries.user-shell "<shell>")`, shared feature
     `includes`, and `homeManager` settings.
  2. Attach `<user>` under `den.hosts.<system>.<host>.users.<user>`
     on target hosts (and optionally add
     `modules/den/hosts/<host>/users/<user>/default.nix`).
  3. For a standalone Home Manager target, add
     `modules/den/homes/<name>/default.nix` declaring
     `den.homes.<system>.<user>` (or `"<user>@<host>"`) and
     `home.stateVersion` (on `den.aspects."<user>@<host>"` or via
     entity `includes` rather than shared `den.aspects.<user>`).
  4. If using `den.aspects.personal.secrets` (or
     `den.aspects.personal.data.backup`), also include `den.aspects.ssh`
     (or configure `programs.ssh.settings` `IdentityFile` /
     `sops.age.sshKeyPaths`), add `<user>_<host>.yaml` or `<user>.yaml`
     to `inputs.my-secrets/secrets/sops/`, and enroll the user's SSH
     key. If using `den.aspects.personal.data.sync` (or standalone
     `den.aspects.syncthing`), emit `syncthingPeers` on the
     `"<user>@<host>"` aspect (`{ host, user, ... }`) or `den.homes`
     aspect (`{ home, ... }`), and add personal sync peers to
     `personalSync.peers`.
  5. Track new files in VCS and run `nix flake check`.
- **Add a feature**:
  1. Create `modules/den/features/<feature>/default.nix` defining
     `den.aspects.<feature>` across classes (`os`, `nixos`, `darwin`,
     `homeManager`, `user`, `persist-host`, `persist-user`,
     `nix-substituters`, `nixpkgs-overlays`) and Den attributes
     (`identities`, `syncthingPeers`). Prefix helper files or folders
     with `_` so `import-tree` does not auto-import them as
     `flake-parts` modules.
  2. If the feature needs a flake input, declare
     `flake-file.inputs.<name>` inside the module and regenerate
     `flake.nix` with `nix run .#write-flake`.
  3. Add `den.aspects.<feature>` to the target host, user, or
     `"<user>@<host>"` `includes` (note that `user-host-content`
     blocks user-included `os`/`nixos`/`darwin` arms from reaching the
     host).
  4. If adding a `readme.sections` entry, register its key in
     `readmeLayout` in
     [`modules/files/default.nix`](modules/files/default.nix) and
     regenerate `README.md` with `nix run .#write-files`.
  5. Track new files in VCS, run `nix fmt`, and verify with
     `nix flake check`.

## Development & Workflow

### Checks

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

### Commands

Inside the devshell (`nix develop`), `den.lib.nh.denShell` exposes
`nh` wrapper commands for targets matching the current system
(defaulting to `build`, e.g., `<os-target> test --ask` or
`<target> switch --ask`), alongside `deploy` (`pkgs.deploy-rs`),
formatters, and git hooks.

```sh
# Enter devshell
nix develop

# Deploy a configured remote host (e.g. glacier)
deploy .#glacier

# Regenerate flake.nix and README.md
nix run .#write-flake
nix run .#write-files

# Format and run checks
nix fmt
nix flake check
```
