{den, ...}: {
  readme.sections.den = {
    order = 200;
    title = "Den Architecture";

    text = ''
      This configuration uses [`den`](https://den.denful.dev/) as a
      context-driven aspect pipeline: entities declare what exists, aspects
      declare per-class configuration, and policies route modules and quirks
      across scopes.
    '';

    sections = {
      entities = {
        order = 100;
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
        order = 200;
        title = "Class Routing & Boundaries";

        text = ''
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
        '';
      };
    };
  };

  den = {
    default.includes = [
      den.batteries.inputs'
      den.batteries.self'
      den.aspects.nix
      den.aspects.nixpkgs
      den.aspects.localization
    ];

    migrations.user-host-content.acknowledged = true;
  };
}
