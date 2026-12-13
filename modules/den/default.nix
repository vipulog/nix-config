{den, ...}: {
  readme.sections.den = {
    title = "Den Architecture";

    text = ''
      This configuration uses [`den`](https://den.denful.dev/) as a
      context-driven aspect pipeline: entities declare what exists, aspects
      declare per-class configuration, and policies route modules and quirks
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
            keyed by `<user>@<host>`, Den composes `den.aspects."<user>@<host>"`
            and `den.aspects.<user>`, binding `host` to the matching declared
            host or to a synthetic classless `{ name, system }` record (leaving
            `host ? class` false so host-OS policies stay inert).
          - **Global defaults (`den.default.includes`)** in
            [`modules/den/default.nix`](modules/den/default.nix) apply to every
            `host`, `user`, and `home` entity.
        '';
      };

      routing = {
        title = "Class Routing & Boundaries";

        text = ''
          - **Strict user-to-host boundary**:
            `den.migrations.user-host-content.acknowledged` is enabled,
            disabling Den's transition defaults that forward user-placed
            host-class config (`os`, `nixos`, `darwin`) to hosts. User aspects
            only reach the host through explicit policies (such as
            `user-persist`, `user-substituters`, and `user-overlays`).
          - **Built-in class routing**: `os` forwards to `host.class` (`nixos`
            or `darwin`), `user` forwards to `users.users.<user>`, and
            `homeManager` forwards to `home-manager.users.<user>` when
            `"homeManager"` is in `user.classes`. Repo-specific cross-scope
            flows use custom classes (`persist-host`, `persist-user`,
            `nix-substituters`, `nixpkgs-overlays`) and quirks (`identities`,
            `syncthingPeers`).
          - **Context vs module arguments**: aspect functions accepting Den
            context (`host`, `user`, `home`) run in Den's pipeline before module
            evaluation, whereas class functions (`config`, `pkgs`, `lib`,
            `osConfig`) are standard NixOS or Home Manager modules.
          - **Inclusion over toggles**: feature presence is controlled by
            `includes` rather than per-feature `enable` flags.
        '';
      };

      recipes = {
        title = "Adding a Host, User, or Feature";

        text = ''
          Stage new `.nix` files with `git add` before running Nix commands so
          flake evaluation includes them.

          - **Add a host**:
            1. Create `modules/den/hosts/<host>/default.nix` declaring
               `den.hosts.<system>.<host>` (setting `channel` to `"unstable"` or
               `"stable"` and `users.<user>.classes`) and `den.aspects.<host>`
               (`includes` and `system.stateVersion`).
            2. Create `modules/den/hosts/<host>/hardware.nix` defining
               `den.aspects.<host>.hardware` (`nixos` or `darwin`).
            3. Optionally add `modules/den/hosts/<host>/users/default.nix`
               (`den.aspects.<host>.provides.to-users`) and
               `modules/den/hosts/<host>/users/<user>/default.nix`
               (`den.aspects."<user>@<host>"` with `den.batteries.primary-user`
               and `home.stateVersion`).
            4. If the host includes `den.aspects.personal.secrets`, add
               `<host>.yaml` (and `<user>_<host>.yaml` if applicable) to
               `inputs.my-secrets/secrets/sops/` and enroll its SSH host key. If
               it includes `den.aspects.personal.data.sync`, emit
               `syncthingPeers` (`{ name, id }`) on the host or `"<user>@<host>"`
               aspect and add the device name to `personalSync.peers` (along
               with non-Nix peers in `personalSync.devices`) in
               [`modules/den/features/personal/data/sync/default.nix`](modules/den/features/personal/data/sync/default.nix).
            5. Stage new files and run `nix flake check`.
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
            4. If using `den.aspects.personal.secrets`, add `<user>_<host>.yaml`
               or `<user>.yaml` to `inputs.my-secrets/secrets/sops/` and enroll
               the user's SSH key. If using `den.aspects.personal.data.sync` (or
               standalone `den.aspects.syncthing`), emit `syncthingPeers` on the
               `"<user>@<host>"` aspect (`{ host, user, ... }`) or `den.homes`
               aspect (`{ home, ... }`), and add personal sync peers to
               `personalSync.peers`.
            5. Stage new files and run `nix flake check`.
          - **Add a feature**:
            1. Create `modules/den/features/<feature>/default.nix` defining
               `den.aspects.<feature>` across classes (`os`, `nixos`, `darwin`,
               `homeManager`, `user`, `persist-host`, `persist-user`,
               `nix-substituters`, `nixpkgs-overlays`) and quirks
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
            5. Stage new files, run `nix fmt`, and verify with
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
