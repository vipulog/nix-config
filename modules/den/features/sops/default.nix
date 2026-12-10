{
  inputs,
  lib,
  ...
}: {
  flake-file.inputs = {
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  den.aspects.sops-nix = {
    nixos = {
      imports = [inputs.sops-nix.nixosModules.sops];
    };

    darwin = {config, ...}: {
      imports = [inputs.sops-nix.darwinModules.sops];

      sops.age.sshKeyPaths = lib.mkIf config.services.openssh.enable (
        lib.pipe config.services.openssh.hostKeys [
          (builtins.filter (k: k.type == "ed25519"))
          (builtins.filter (k: !(lib.hasPrefix "/run/secrets" k.path)))
          (map (k: k.path))
          lib.mkDefault
        ]
      );
    };

    homeManager = {config, ...}: let
      expandHome = p:
        if lib.hasPrefix "~/" p
        then "${config.home.homeDirectory}/${lib.removePrefix "~/" p}"
        else p;

      sshIdentities = lib.pipe (lib.attrValues config.programs.ssh.settings) [
        (map (entry: entry.data.IdentityFile or null))
        (builtins.filter (v: v != null))
        (builtins.concatMap lib.toList)
        (builtins.filter (p: p != "none"))
        (map expandHome)
        lib.unique
      ];
    in {
      imports = [inputs.sops-nix.homeManagerModules.sops];

      sops.age.sshKeyPaths =
        lib.mkIf
        config.programs.ssh.enable
        (lib.mkDefault sshIdentities);
    };
  };
}
