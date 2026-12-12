{lib, ...}: {
  den.homes = {
    x86_64-linux.tux = {};
    aarch64-linux.tux = {};
  };

  den.aspects.tux = {
    homeManager = {home ? null, ...}:
      lib.optionalAttrs (home != null) {
        home.stateVersion = "26.05";
      };
  };
}
