{den, ...}: {
  den.aspects.personal.data.sync = let
    mkSharedModule = {syncthingPeers}: {
      config,
      lib,
      ...
    }: let
      inherit (lib) mkOption types;
      cfg = config.personalSync;
      pd = config.personalData;
      helpers = import ./_helpers.nix {inherit lib;};

      deviceSubmodule = types.submodule {
        options = {
          id = mkOption {
            type = types.str;
            description = "Syncthing device ID.";
          };

          datasets = mkOption {
            type = types.nullOr (types.listOf types.str);
            default = null;
            description = "Synced dataset keys (null means all).";
          };

          excludeDatasets = mkOption {
            type = types.listOf types.str;
            default = [];
            description = "Excluded dataset keys.";
          };
        };
      };

      excludeGroupSubmodule = types.submodule {
        options = {
          deletable = mkOption {
            type = types.nullOr types.bool;
            default = null;
            description = "Override `excludeGroupDefaults.deletable`.";
          };

          recursive = mkOption {
            type = types.nullOr types.bool;
            default = null;
            description = "Override `excludeGroupDefaults.recursive`.";
          };
        };
      };

      folderSubmodule = types.submodule {
        options = {
          fsWatcherDelayS = mkOption {
            type = types.nullOr types.int;
            default = null;
            description = "Watcher delay in seconds.";
          };

          ignorePerms = mkOption {
            type = types.nullOr types.bool;
            default = null;
            description = "Override `folderDefaults.ignorePerms`.";
          };

          versioning = mkOption {
            type = types.nullOr (types.attrsOf types.anything);
            default = null;
            description = "Override `folderDefaults.versioning`.";
          };

          extraIgnorePatterns = mkOption {
            type = types.listOf types.str;
            default = [];
            description = "Extra Syncthing ignore patterns.";
          };
        };
      };

      knownDatasets = builtins.attrNames pd.datasets;

      connectedPeers = helpers.connectedPeers {
        inherit (cfg) device hubs extraLinks;

        knownDevices =
          if cfg.peers == null
          then builtins.attrNames cfg.devices
          else
            builtins.filter
            (d: builtins.elem d cfg.peers)
            (builtins.attrNames cfg.devices);
      };
    in {
      options.personalSync = {
        device = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Key in `personalSync.devices` representing this node.";
        };

        peers = mkOption {
          type = types.nullOr (types.listOf types.str);
          default = null;
          description = "Personal sync peer names (null means all).";
        };

        hubs = mkOption {
          type = types.listOf types.str;
          default = [];
          description = "Devices all non-hub nodes connect to.";
        };

        extraLinks = mkOption {
          type = types.listOf (types.listOf types.str);
          default = [];
          description = "Extra symmetric peer pairs beyond hubs.";
        };

        devices = mkOption {
          type = types.attrsOf deviceSubmodule;
          default = {};
          description = "Syncthing fleet device registry.";
        };

        excludeGroupDefaults = {
          deletable = mkOption {
            type = types.bool;
            default = false;
            description = "Default `(?d)` prefix behavior in `.stignore`.";
          };

          recursive = mkOption {
            type = types.bool;
            default = false;
            description = "Default `**/` prefix behavior in `.stignore`.";
          };
        };

        excludeGroups = mkOption {
          type = types.attrsOf excludeGroupSubmodule;
          default = {};
          description = "Per-group overrides for `personalData.excludeGroups`.";
        };

        folderDefaults = {
          ignorePerms = mkOption {
            type = types.bool;
            default = true;
            description = "Default `ignorePerms` for synced folders.";
          };

          versioning = mkOption {
            type = types.attrsOf types.anything;
            description = "Default versioning config for synced folders.";

            default = {
              type = "staggered";

              params = {
                cleanInterval = "3600";
                maxAge = "604800";
              };
            };
          };
        };

        folders = mkOption {
          type = types.attrsOf folderSubmodule;
          default = {};
          description = "Per-dataset Syncthing folder overrides.";
        };
      };

      config = {
        personalSync = {
          hubs = ["glacier"];

          peers = [
            "glacier"
            "tux@igloo"
            "np2"
          ];

          devices = lib.mkMerge [
            (helpers.mkPeerDevices cfg.peers syncthingPeers)

            {
              np2 = {
                id = "WCL2VTA-FIYGHZ2-KAF4EDY-IVM3JDJ-5EUUGNX-5R3DP6F-ZNKEA7A-7SMNWQJ";
                excludeDatasets = ["projects"];
              };
            }
          ];

          excludeGroups = {
            devArtifacts.deletable = true;

            mediaJunk = {
              deletable = true;
              recursive = true;
            };
          };

          folders.projects.fsWatcherDelayS = 30;
        };

        services.syncthing.settings = {
          devices = lib.genAttrs connectedPeers (peer: {
            inherit (cfg.devices.${peer}) id;
          });

          folders = lib.listToAttrs (
            map (helpers.mkFolder {
              inherit pd cfg;
              peers = connectedPeers;
            })
            (helpers.datasetsForDevice knownDatasets cfg.devices.${cfg.device})
          );
        };
      };
    };
  in {
    includes = [
      den.aspects.personal.data
      den.aspects.syncthing
    ];

    nixos = {
      host,
      lib,
      syncthingPeers,
      ...
    }: {
      imports = [(mkSharedModule {inherit syncthingPeers;})];
      personalSync.device = lib.mkDefault host.name;
    };

    homeManager = {
      lib,
      user,
      home ? null,
      host ? null,
      syncthingPeers,
      ...
    }: let
      deviceName =
        if home != null
        then home.name
        else "${user.name}@${host.name}";
    in {
      imports = [(mkSharedModule {inherit syncthingPeers;})];
      personalSync.device = lib.mkDefault deviceName;
    };
  };
}
