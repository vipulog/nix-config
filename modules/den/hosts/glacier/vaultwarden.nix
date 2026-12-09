{den, ...}: {
  den.aspects.glacier.vaultwarden = {
    includes = [den.aspects.glacier.vaultwarden.backup];

    nixos = {config, ...}: let
      svc = config.glacier.services.vaultwarden;
    in {
      glacier.services.vaultwarden = {
        subdomain = "vault";
        port = 8000;

        homepage = {
          group = "Your data";
          order = 20;
          title = "Vaultwarden";
          icon = "vaultwarden.svg";
          description = "Password Manager";
        };
      };

      sops = {
        secrets.vaultwarden-admin-token = {};

        templates.vaultwarden-env.content = ''
          ADMIN_TOKEN=${config.sops.placeholder.vaultwarden-admin-token}
        '';
      };

      services.vaultwarden = {
        enable = true;
        domain = svc.fqdn;
        dbBackend = "sqlite";
        backupDir = "/var/backup/vaultwarden";
        environmentFile = config.sops.templates.vaultwarden-env.path;

        config = {
          DATA_FOLDER = "/srv/vaultwarden";
          SIGNUPS_ALLOWED = false;
          ROCKET_ADDRESS = svc.host;
          ROCKET_PORT = svc.port;
        };
      };

      systemd = {
        services.vaultwarden.serviceConfig = {
          ReadWritePaths = ["/srv/vaultwarden"];
        };

        tmpfiles.rules = [
          "d /srv/vaultwarden 0700 vaultwarden vaultwarden -"
        ];
      };
    };

    persist-host = {
      directories = {
        "/var/backup/vaultwarden" = {
          enable = true;
          user = "vaultwarden";
          group = "vaultwarden";
          mode = "0700";
        };
      };
    };

    backup = {
      nixos = {
        config,
        pkgs,
        lib,
        ...
      }: let
        inherit (config.sops) templates secrets placeholder;
      in {
        services.restic.backups.vaultwarden-backup = {
          repository = "b2:vipulog:vaultwarden-backup";

          environmentFile = templates.vaultwarden-backup-restic-b2-env.path;
          passwordFile = secrets.vaultwarden-backup-restic-password.path;

          initialize = true;
          runCheck = true;

          paths = [
            "/var/backup/vaultwarden"
          ];

          backupPrepareCommand = lib.concatStringsSep " " [
            "${pkgs.systemd}/bin/systemctl"
            "start"
            "--wait"
            "backup-vaultwarden.service"
          ];

          pruneOpts = [
            "--keep-daily 7"
            "--keep-weekly 4"
            "--keep-monthly 12"
          ];

          timerConfig = {
            OnCalendar = "02:00";
            Persistent = true;
            RandomizedDelaySec = "30m";
          };
        };

        sops = {
          secrets = {
            vaultwarden-backup-b2-app-key-id = {};
            vaultwarden-backup-b2-app-key = {};
            vaultwarden-backup-restic-password = {};
          };

          templates.vaultwarden-backup-restic-b2-env.content = ''
            B2_ACCOUNT_ID=${placeholder.vaultwarden-backup-b2-app-key-id}
            B2_ACCOUNT_KEY=${placeholder.vaultwarden-backup-b2-app-key}
          '';
        };
      };

      persist-host = {
        directories = {
          "/var/cache/restic-backups-vaultwarden-backup" = {
            enable = true;
            mode = "0700";
          };
        };
      };
    };
  };
}
