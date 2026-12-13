{
  den,
  inputs,
  lib,
  ...
}: {
  readme.sections.den.sections.secrets = {
    title = "Secrets & SSH Age Keys";

    text = ''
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
    '';
  };

  flake-file.inputs = {
    my-secrets = {
      url = "github:vipulog/nix-secrets/main";

      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
        git-hooks-nix.follows = "git-hooks-nix";
        treefmt-nix.follows = "treefmt-nix";
      };
    };
  };

  den.aspects.personal.secrets = let
    sopsDir = "${inputs.my-secrets}/secrets/sops";

    sharedModule = {
      options.personalSecrets = {
        sopsDir = lib.mkOption {
          type = lib.types.path;
          readOnly = true;
          default = sopsDir;
          description = "Base directory containing personal SOPS files.";

          defaultText =
            lib.literalExpression
            ''"''${inputs.my-secrets}/secrets/sops"'';
        };

        sharedSopsFile = lib.mkOption {
          type = lib.types.path;
          readOnly = true;
          default = "${sopsDir}/shared.yaml";
          description = "SOPS file for secrets shared across hosts and users.";

          defaultText =
            lib.literalExpression
            ''"''${inputs.my-secrets}/secrets/sops/shared.yaml"'';
        };
      };
    };
  in {
    includes = [den.aspects.sops-nix];

    os = {host, ...}: {
      imports = [sharedModule];
      sops.defaultSopsFile = lib.mkDefault "${sopsDir}/${host.name}.yaml";
    };

    homeManager = {
      user,
      host ? null,
      ...
    }: let
      name =
        if host == null
        then user.name
        else "${user.name}_${host.name}";
    in {
      imports = [sharedModule];
      sops.defaultSopsFile = lib.mkDefault "${sopsDir}/${name}.yaml";
    };
  };
}
