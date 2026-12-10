{
  den.aspects.niri-de.dms.greeter = {
    nixos = {
      services.displayManager.dux-greeter = {
        enable = true;
        compositor.name = "niri";
      };
    };

    persist-host = {
      directories = {
        "/var/lib/dms-greeter" = {
          enable = true;
          user = "dms-greeter";
          group = "dms-greeter";
          mode = "0750";
        };
      };
    };
  };
}
