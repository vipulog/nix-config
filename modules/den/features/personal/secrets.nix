{
  den,
  inputs,
  lib,
  ...
}: let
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

  den.aspects.personal.secrets = {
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
