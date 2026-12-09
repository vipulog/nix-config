{
  den.aspects.niri-de.dms.session = {
    homeManager = {config, ...}: let
      homeDir = config.home.homeDirectory;
    in {
      programs.dank-material-shell = {
        session = {
          wallpaperCyclingEnabled = false;
          wallpaperCyclingRecursive = true;
          wallpaperCyclingFolderPath = "${homeDir}/Pictures/Wallpapers";
          wallpaperCyclingRandom = true;
          wallpaperTransition = "random";
          terminalOverride = "alacritty";

          dockPins.dock = [
            "Alacritty"
            "firefox"
            "thunar"
            "net.lutris.Lutris"
            "nvim"
            "dev.zed.Zed"
          ];

          desktopWidgetInstancePositions = {
            lock_date._synced = {
              x = 0.016;
              y = 0.028;
            };
          };

          configVersion = 7;
        };
      };
    };
  };
}
