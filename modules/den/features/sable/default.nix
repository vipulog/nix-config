{
  flake-file.inputs = {
    sable = {
      url = "github:SableClient/sable-next/v26.11.4";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  den.aspects.sable = let
    # Sable stores per-account Matrix crypto databases as sibling directories
    # (`<XDG_DATA_HOME>/moe.sable.client-account-aN`) rather than inside
    # `moe.sable.client/`. Isolate XDG_DATA_HOME under a single persisted dir so
    # both the session registry and any allocated account stores survive reboots.
    mkSable = {
      pkgs,
      inputs',
    }: let
      pkg = inputs'.sable.packages.sable-desktop;
    in
      pkgs.symlinkJoin {
        name = "sable-desktop-wrapped-${pkg.version}";
        paths = [pkg];
        nativeBuildInputs = [pkgs.makeWrapper];
        inherit (pkg) meta;

        postBuild = ''
          wrapProgram $out/bin/sable \
            --run 'export XDG_DATA_HOME="$HOME/.local/share/sable"'
        '';
      };
  in {
    os = {
      pkgs,
      inputs',
      ...
    }: {
      environment.systemPackages = [
        (mkSable {inherit pkgs inputs';})
      ];
    };

    homeManager = {
      pkgs,
      inputs',
      ...
    }: {
      home.packages = [
        (mkSable {inherit pkgs inputs';})
      ];
    };

    persist-user = {
      directories = {
        ".config/moe.sable.client.electron".enable = true;
        ".local/share/sable".enable = true;
      };
    };
  };
}
