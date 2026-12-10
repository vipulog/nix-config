{lib, ...}: {
  den.aspects.syncthing = {
    nixos = {
      services.syncthing.enable = true;
    };

    homeManager = {
      services.syncthing.enable = true;
    };

    persist-host = {
      directories = {
        "/var/lib/syncthing" = {
          enable = lib.mkDefault true;
          user = "syncthing";
          group = "syncthing";
          mode = "0700";
        };
      };
    };

    persist-user = {
      directories = {
        ".config/syncthing".enable = true;
      };
    };
  };
}
