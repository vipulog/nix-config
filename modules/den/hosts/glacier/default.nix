{den, ...}: {
  den.hosts.aarch64-linux.glacier = {
    channel = "unstable";
    deploy.enable = true;

    users.root = {
      classes = ["user"];
    };
  };

  den.aspects.glacier = {
    includes = [
      den.aspects.glacier.hardware
      den.aspects.ephemeral-host
      den.aspects.disko.btrfs-impermanence
      den.aspects.personal.secrets
      den.aspects.personal.data
      den.aspects.personal.data.sync
      den.aspects.personal.data.backup
      den.aspects.sshd
      den.aspects.tailscale
      den.aspects.glacier.postgresql
      den.aspects.glacier.services
      den.aspects.glacier.reverse-proxy
      den.aspects.glacier.homepage
      den.aspects.glacier.syncthing
      den.aspects.glacier.vaultwarden
      den.aspects.glacier.immich
      den.aspects.glacier.paperless
      den.aspects.glacier.beszel
      den.aspects.glacier.ntfy
      den.aspects.glacier.uptime-kuma
    ];

    syncthingPeers = {host, ...}: {
      inherit (host) name;
      id = "GWKJUX2-RIITNN7-RCYJ3IH-TQQ25E6-CNU5GIU-X2BF25J-RGFHJLK-73XAXQ7";
    };

    nixos = {
      config,
      identities,
      ...
    }: let
      tuxKeys = map (i: i.sshPublicKey) (
        builtins.filter
        (i: (i.user or null) == "tux" && i ? sshPublicKey)
        identities
      );
    in {
      boot = {
        kernelParams = [
          "console=tty1"
          "console=ttyAMA0,115200"
        ];

        loader = {
          efi.canTouchEfiVariables = true;

          systemd-boot = {
            enable = true;
            configurationLimit = 10;
          };
        };
      };

      disko.btrfsImpermanence.device = "/dev/sda";

      zramSwap = {
        enable = true;
        algorithm = "zstd";
        memoryPercent = 50;
        priority = 100;
      };

      fileSystems."/srv" = {
        device = "/dev/disk/by-label/srv";
        fsType = "btrfs";
        options = ["defaults" "noatime"];
      };

      sops.secrets = {
        root-password.neededForUsers = true;
        tailscale-auth-key = {};
      };

      networking.useDHCP = true;

      services = {
        openssh.openFirewall = false;

        tailscale = {
          extraSetFlags = ["--operator=root"];
          authKeyFile = config.sops.secrets.tailscale-auth-key.path;
        };
      };

      users.users.root = {
        hashedPasswordFile = config.sops.secrets.root-password.path;
        openssh.authorizedKeys.keys = tuxKeys;
      };

      personalData = {
        rootDir = "/srv/syncthing";
        persist = false;
      };

      system.stateVersion = "26.05";
    };

    persist-host = {
      directories = {
        "/var/log".enable = true;
      };
    };
  };
}
