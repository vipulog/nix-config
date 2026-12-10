{inputs, ...}: {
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

    darwin = {
      imports = [inputs.sops-nix.darwinModules.sops];
    };

    homeManager = {
      imports = [inputs.sops-nix.homeManagerModules.sops];
    };
  };
}
