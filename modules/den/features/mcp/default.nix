{
  den,
  inputs,
  ...
}: {
  flake-file.inputs = {
    mcp-servers-nix = {
      url = "github:natsukium/mcp-servers-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  den.aspects.mcp = {
    includes = [(den.batteries.unfree ["google-chrome"])];

    os = {
      pkgs,
      inputs',
      ...
    }: {
      environment.systemPackages = [
        pkgs.mcp-nixos
        pkgs.github-mcp-server
        inputs'.mcp-servers-nix.packages.chrome-devtools-mcp
      ];
    };

    homeManager = {
      imports = [inputs.mcp-servers-nix.homeManagerModules.default];

      programs.mcp.enable = true;

      mcp-servers.programs = {
        nixos.enable = true;
        github.enable = true;
        chrome-devtools.enable = true;
      };
    };
  };
}
