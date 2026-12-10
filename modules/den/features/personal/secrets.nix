{
  den,
  inputs,
  lib,
  ...
}: {
  readme.sections.den.sections.secrets = {
    order = 600;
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
        `<user>_<host>.yaml` for hosted Home Manager users, or `<user>.yaml`
        for standalone homes — and exposes `personalSecrets.sharedSopsFile`
        (`shared.yaml`).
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
