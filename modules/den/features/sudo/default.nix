{
  den.aspects.sudo = {
    nixos = {
      security.sudo.enable = true;
    };

    persist-host = {
      directories = {
        "/var/db/sudo".enable = true;
      };
    };

    homeManager = {
      lib,
      pkgs,
      ...
    }: {
      home.packages =
        lib.optionals
        pkgs.stdenv.hostPlatform.isLinux
        [pkgs.sudo];
    };
  };
}
