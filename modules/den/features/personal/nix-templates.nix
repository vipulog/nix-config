{inputs, ...}: {
  flake-file.inputs = {
    my-templates = {
      url = "github:vipulog/nix-templates";

      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
      };
    };
  };

  den.aspects.personal.nix-templates = let
    sharedModule = {
      nix.registry.my-templates.flake = inputs.my-templates;
    };
  in {
    os = {
      imports = [sharedModule];
    };

    homeManager = {
      imports = [sharedModule];
    };
  };
}
