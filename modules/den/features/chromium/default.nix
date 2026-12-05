{
  den.aspects.chromium = let
    sharedModule = {
      programs.chromium.enable = true;
    };
  in {
    nixos = {
      imports = [sharedModule];
    };

    homeManager = {
      imports = [sharedModule];
    };
  };
}
