{
  den,
  lib,
  inputs,
  ...
}: {
  flake-file.inputs = {
    preservation.url = "github:nix-community/preservation";
  };

  den = {
    classes = {
      persist-host.description = "Host-level persist module.";
      persist-user.description = "User-level persist module.";
    };

    policies = let
      inherit (den.lib) policy;
    in {
      persist-host = {host, ...}:
        lib.optional (host ? class) (
          policy.route {
            fromClass = "persist-host";
            intoClass = host.class;
            path = ["ephemeralHost" "persistHost"];
            guard = {options, ...}: options ? ephemeralHost;
          }
        );

      persist-user = {
        host,
        user,
        home ? null,
        ...
      }:
        lib.optional (host ? class && home == null) (
          policy.route {
            fromClass = "persist-user";
            intoClass = host.class;
            path = ["ephemeralHost" "persistUser" user.name];
            receiver = host;
            guard = {options, ...}: options ? ephemeralHost;
          }
        );
    };

    aspects.ephemeral-host = {
      includes = [den.aspects.ephemeral-host.persist-defaults];

      nixos = {
        lib,
        options,
        config,
        ...
      }: let
        cfg = config.ephemeralHost;
        helpers = import ./_helpers.nix {inherit lib;};
        inherit (helpers) mkPersistSubmodule persistToPreservation;
        persistSubmodule = mkPersistSubmodule {inherit options;};
      in {
        imports = [inputs.preservation.nixosModules.default];

        options.ephemeralHost = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Whether to enable ephemeral host.";
          };

          nixMp = lib.mkOption {
            type = lib.types.str;
            default = "/nix";
            description = "Mountpoint for the nix store.";
          };

          persistMp = lib.mkOption {
            type = lib.types.str;
            default = "/persistent";
            description = "Mountpoint for the persistent data.";
          };

          persistHost = lib.mkOption {
            type = persistSubmodule;
            default = {};
            description = "Host-level persist definitions.";
          };

          persistUser = lib.mkOption {
            type = lib.types.attrsOf persistSubmodule;
            default = {};
            description = "User-level persist definitions.";
          };
        };

        config = lib.mkIf cfg.enable {
          fileSystems = {
            "${cfg.nixMp}".neededForBoot = true;
            "${cfg.persistMp}".neededForBoot = true;
          };

          preservation = {
            enable = true;

            preserveAt.${cfg.persistMp} = {
              files = persistToPreservation cfg.persistHost.files;
              directories = persistToPreservation cfg.persistHost.directories;

              users = lib.pipe cfg.persistUser [
                (lib.mapAttrs (
                  _username: userPersist: {
                    files = persistToPreservation userPersist.files;
                    directories = persistToPreservation userPersist.directories;
                  }
                ))
              ];
            };
          };
        };
      };

      persist-defaults = {
        nixos = {config, ...}: let
          inherit (config.ephemeralHost) persistMp;
        in {
          boot.initrd.systemd.tmpfiles.settings = {
            preservation."/sysroot/state/etc/machine-id".f = {
              argument = "uninitialized";
            };
          };

          systemd.services.systemd-machine-id-commit = {
            unitConfig.ConditionPathIsMountPoint = [
              ""
              "${persistMp}/etc/machine-id"
            ];

            serviceConfig.ExecStart = [
              ""
              "systemd-machine-id-setup --commit --root ${persistMp}"
            ];
          };
        };

        persist-host = {
          directories = {
            "/var/lib/nixos" = {
              enable = true;
              inInitrd = true;
            };

            "/var/lib/systemd/timers".enable = true;
          };

          files = {
            "/etc/machine-id" = {
              enable = true;
              inInitrd = true;
              how = "symlink";
              configureParent = true;
            };
          };
        };

        persist-user = {
          files = {
            ".config/mimeapps.list".enable = true;
          };

          directories = {
            "Documents".enable = true;
            "Music".enable = true;
            "Pictures".enable = true;
            "Videos".enable = true;
            "Projects".enable = true;

            ".local/share/keyrings" = {
              enable = true;
              mode = "0700";
            };
          };
        };
      };
    };
  };
}
