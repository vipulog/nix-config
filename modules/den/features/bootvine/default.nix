{inputs, ...}: {
  flake-file.inputs = {
    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";

      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
      };
    };
  };

  den.aspects.bootvine = {
    nix-substituters.bootvine = {
      url = "https://wvhulle.cachix.org";
      key = "wvhulle.cachix.org-1:heXx8DZMiRsKUx6l1TxNoF+Nmtmz66QEdsonQzc1ir0=";
    };

    nixos = {
      imports = [inputs.bootvine.nixosModules.default];
      services.bootvine.enable = true;
    };
  };
}
