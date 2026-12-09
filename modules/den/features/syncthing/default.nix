{
  den.aspects.syncthing = {
    nixos = {
      services.syncthing.enable = true;
    };

    homeManager = {
      services.syncthing.enable = true;
    };

    persist-user = {
      directories = {
        ".config/syncthing".enable = true;
      };
    };
  };
}
