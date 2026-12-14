{inputs, ...}: {
  imports = [(inputs.treefmt-nix + "/flake-module.nix")];

  flake-file.inputs = {
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      flake = false;
    };
  };

  perSystem = {
    treefmt = {
      programs = {
        alejandra.enable = true;
        deadnix.enable = true;
        shellcheck.enable = true;
        shfmt.enable = true;
      };

      settings = {
        excludes = ["flake.nix"];
      };
    };
  };
}
