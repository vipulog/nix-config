{inputs, ...}: {
  flake-file.inputs = {
    nur = {
      url = "github:nix-community/NUR";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
      };
    };
  };

  den.aspects.nur = {
    nixpkgs-overlays.nur = {
      overlay = inputs.nur.overlays.default;
    };
  };
}
