{den, ...}: {
  den.hosts.x86_64-linux.igloo = {
    channel = "unstable";

    users.tux = {
      classes = ["homeManager"];
    };
  };

  den.aspects.igloo = {
    includes = [
      den.aspects.igloo.hardware
      den.aspects.ephemeral-host
      den.aspects.disko.btrfs-impermanence
      den.aspects.igloo.snapper
      den.aspects.home-manager
      den.aspects.nur
      den.aspects.bootvine
      den.aspects.personal.secrets
      den.aspects.sudo
      den.aspects.sshd
      den.aspects.tailscale
      den.aspects.niri-de
      den.aspects.podman
      den.aspects.waydroid
      den.aspects.kdeconnect
      den.aspects.gaming
      den.aspects.neovim
    ];

    nixos = {config, ...}: {
      boot.loader = {
        efi.canTouchEfiVariables = true;

        systemd-boot = {
          enable = true;
          configurationLimit = 10;
        };
      };

      hardware.bluetooth.enable = true;
      networking.networkmanager.enable = true;

      zramSwap = {
        enable = true;
        algorithm = "zstd";
        memoryPercent = 50;
        priority = 100;
      };

      disko.btrfsImpermanence = {
        device = "/dev/nvme0n1";
        swap.enable = true;
        snapshots = true;
      };

      services.displayManager = {
        autoLogin = {
          enable = true;
          user = "tux";
        };

        dux-greeter = {
          configHome = "/home/tux";
        };
      };

      sops.secrets = {
        tux-password.neededForUsers = true;
        tailscale-auth-key = {};
      };

      services.tailscale = {
        extraSetFlags = ["--operator=tux"];
        authKeyFile = config.sops.secrets.tailscale-auth-key.path;
      };

      system.stateVersion = "26.05";
    };

    persist-host = {
      directories = {
        "/var/lib/bluetooth".enable = true;
        "/etc/NetworkManager/system-connections".enable = true;
      };
    };
  };
}
