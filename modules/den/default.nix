{den, ...}: {
  readme.sections.den = {
    title = "Den Architecture";

    text = ''
      This configuration uses [`den`](https://den.denful.dev/) as a
      context-driven aspect pipeline: entities declare what exists, aspects
      declare per-class configuration, and policies route modules and attributes
      across scopes.
    '';

    sections = {
      entities = {
        title = "Entities & Aspect Composition";

        text = ''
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
        '';
      };

      routing = {
        title = "Class Routing & Boundaries";

        text = ''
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
        '';
      };

      recipes = {
        title = "Adding a Host, User, or Feature";

        text = ''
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
        '';
      };
    };
  };

  den = {
    default.includes = [
      den.batteries.inputs'
      den.batteries.self'
      den.policies.identities
      den.policies.syncthing-peers
      den.aspects.nix
      den.aspects.nixpkgs
      den.aspects.localization
    ];

    migrations.user-host-content.acknowledged = true;
  };
}
