{
  den.aspects.glacier.syncthing = {
    nixos = {
      config,
      lib,
      ...
    }: let
      svc = config.glacier.services.syncthing;
      pd = config.personalData;
    in {
      glacier.services.syncthing = {
        subdomain = "sync";
        port = 8384;

        proxy.extraConfig = ''
          proxy_buffering off;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          send_timeout 600s;
        '';

        homepage = {
          group = "Your data";
          order = 10;
          title = "Syncthing";
          icon = "syncthing.svg";
          description = "File Synchronization";
        };
      };

      services.syncthing = {
        dataDir = pd.rootDir;
        guiAddress = svc.localAddr;
        settings.gui.insecureSkipHostcheck = true;
      };

      systemd.services.syncthing.serviceConfig = {
        UMask = "0007";
      };

      users = {
        groups.synced = {};

        users.syncthing = {
          createHome = lib.mkForce false;

          extraGroups = lib.pipe pd.datasets [
            (lib.mapAttrsToList (_: ds: ds.posixGroup))
            (lib.concat ["synced"])
            (lib.filter (g: g != null))
            lib.unique
          ];
        };
      };

      systemd.tmpfiles.rules = builtins.concatLists [
        ["d ${pd.rootDir} 0710 syncthing synced -"]

        (lib.pipe pd.datasets [
          (lib.filterAttrs (_: ds: ds.posixGroup != null))
          (lib.mapAttrsToList (
            _: ds: "d ${ds.path} 2770 syncthing ${ds.posixGroup} -"
          ))
        ])
      ];
    };

    persist-host = {
      directories = {
        "/var/lib/syncthing".enable = false;
      };
    };
  };
}
