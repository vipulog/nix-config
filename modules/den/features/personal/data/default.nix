{
  readme.sections.den.sections.personal-data = {
    title = "Personal Data Catalog";

    text = ''
      [`modules/den/features/personal/data/`](modules/den/features/personal/data/)
      centralizes directory definitions (`personalData.datasets`) and shared
      ignore vocabularies (`personalData.excludeGroups`) once across `os` and
      `homeManager`, so storage, persistence, sync, and backup derive from a
      single source of truth:

      - **Root & ownership**: `personalData.rootDir` defaults to
        `home.homeDirectory` on Home Manager and is set explicitly on hosts;
        NixOS hosts automatically create each dataset's declared `posixGroup`.
      - **Automatic persistence**: each scope's `personalData` drives its own
        persistence when `persist = true` — `os` emits to `persist-host` (when
        `rootDir` is set), and hosted `homeManager` emits home-relative paths to
        `persist-user` (when `rootDir` is at or inside `home.homeDirectory`).
      - **Sync & backup**: `personal.data.sync` reads Nix device IDs from
        `syncthingPeers` (filtered by `personalSync.peers`), keeps non-Nix peers
        and per-device dataset/exclude rules in `personalSync.devices`, and
        compiles Syncthing hub/peer topologies and `.stignore` patterns from
        `personalData`; `personal.data.backup` compiles Restic backup paths and
        exclusion rules from the same datasets and `excludeGroups`.
    '';
  };

  den.aspects.personal.data = let
    sharedModule = {
      config,
      lib,
      ...
    }: let
      inherit (lib) mkOption types;
      cfg = config.personalData;

      excludeGroupSubmodule = types.submodule {
        options = {
          patterns = mkOption {
            type = types.listOf types.str;
            default = [];
            description = "Tool-neutral glob patterns.";
          };
        };
      };

      datasetSubmodule = types.submodule ({
        name,
        config,
        ...
      }: {
        options = {
          dir = mkOption {
            type = types.str;
            default = name;
            description = "Directory name relative to `personalData.rootDir`.";
          };

          path = mkOption {
            type = types.str;
            readOnly = true;
            default = "${lib.removeSuffix "/" cfg.rootDir}/${config.dir}";
            description = "Resolved absolute path to this dataset.";

            defaultText =
              lib.literalExpression
              ''"''${config.personalData.rootDir}/''${config.dir}"'';
          };

          excludeGroups = mkOption {
            type = types.listOf types.str;
            default = [];
            description = "Exclude group names applicable to this dataset.";
          };

          posixGroup = mkOption {
            type = types.nullOr types.str;
            default = null;
            description = "Optional shared POSIX group.";
          };
        };
      });
    in {
      options.personalData = {
        rootDir = mkOption {
          type = types.str;
          description = "Base directory containing personal datasets.";
        };

        persist = mkOption {
          type = types.bool;
          default = true;
          description = "Whether to persist datasets on ephemeral hosts.";
        };

        excludeGroups = mkOption {
          type = types.attrsOf excludeGroupSubmodule;
          default = {};
          description = "Reusable tool-neutral exclude pattern vocabularies.";
        };

        datasets = mkOption {
          type = types.attrsOf datasetSubmodule;
          default = {};
          description = "Personal data domains.";
        };
      };
      config = {
        personalData = {
          excludeGroups = {
            mediaJunk.patterns = [
              ".thumbnails"
              ".trashed*"
            ];

            editorTemp.patterns = [
              "*.swp"
              "*.swo"
              "*~"
              ".#*"
              "#*#"
            ];

            devLogs.patterns = [
              "npm-debug.log*"
              "yarn-debug.log*"
              "yarn-error.log*"
              ".pnpm-debug.log*"
            ];

            devArtifacts.patterns = [
              ".direnv"
              ".devenv"
              "node_modules"
              ".next"
              ".nuxt"
              ".svelte-kit"
              ".astro"
              ".turbo"
              ".parcel-cache"
              ".vite"
              ".eslintcache"
              ".stylelintcache"
              "*.tsbuildinfo"
              ".venv"
              "venv"
              "__pycache__"
              "*.py[cod]"
              "*.egg-info"
              ".pytest_cache"
              ".mypy_cache"
              ".ruff_cache"
              ".tox"
              ".nox"
              ".ipynb_checkpoints"
              "htmlcov"
              ".coverage"
              ".clangd"
              ".ccls-cache"
              "CMakeFiles"
              "CMakeCache.txt"
              "*.o"
              "*.obj"
              ".gradle"
              ".mvn"
            ];
          };

          datasets = {
            backups = {
              dir = "Backups";
              posixGroup = "personal-backups";
            };

            dcim = {
              dir = "DCIM";
              posixGroup = "personal-media";
              excludeGroups = ["mediaJunk"];
            };

            documents = {
              dir = "Documents";
              posixGroup = "personal-docs";
            };

            music = {
              dir = "Music";
              posixGroup = "personal-music";
              excludeGroups = ["mediaJunk"];
            };

            pictures = {
              dir = "Pictures";
              posixGroup = "personal-media";
              excludeGroups = ["mediaJunk"];
            };

            projects = {
              dir = "Projects";
              posixGroup = "personal-projects";
              excludeGroups = ["editorTemp" "devLogs" "devArtifacts"];
            };

            recordings = {
              dir = "Recordings";
              posixGroup = "personal-recordings";
              excludeGroups = ["mediaJunk"];
            };

            videos = {
              dir = "Videos";
              posixGroup = "personal-media";
              excludeGroups = ["mediaJunk"];
            };
          };
        };
      };
    };
  in {
    os = {
      imports = [sharedModule];
    };

    nixos = {
      config,
      lib,
      ...
    }: {
      users.groups = lib.pipe config.personalData.datasets [
        (lib.mapAttrsToList (_: ds: ds.posixGroup))
        (lib.filter (g: g != null))
        lib.unique
        (names: lib.genAttrs names (_: {}))
      ];
    };

    homeManager = {
      config,
      lib,
      ...
    }: {
      imports = [sharedModule];
      personalData.rootDir = lib.mkDefault config.home.homeDirectory;
    };

    persist-host = {
      config,
      options,
      lib,
      ...
    }: let
      hasPd = config ? personalData;
      cfg = config.personalData;
      hasRootDir = options.personalData.rootDir.isDefined or false;
    in
      lib.optionalAttrs (hasPd && cfg.persist && hasRootDir) {
        directories =
          lib.mapAttrs' (_: ds:
            lib.nameValuePair ds.path {enable = lib.mkDefault true;})
          cfg.datasets;
      };

    persist-user = {
      config,
      lib,
      user,
      ...
    }: let
      hmCfg =
        if config ? home-manager && config.home-manager.users ? ${user.userName}
        then config.home-manager.users.${user.userName}
        else null;

      pd =
        if hmCfg != null && hmCfg ? personalData
        then hmCfg.personalData
        else null;

      homeDir =
        if hmCfg != null
        then lib.removeSuffix "/" hmCfg.home.homeDirectory
        else null;

      rootDir =
        if pd != null
        then lib.removeSuffix "/" pd.rootDir
        else null;

      relRoot =
        if rootDir == null || homeDir == null
        then null
        else if rootDir == homeDir
        then ""
        else if lib.hasPrefix "${homeDir}/" rootDir
        then lib.removePrefix "${homeDir}/" rootDir
        else null;

      toHomeRelDir = ds:
        if relRoot == ""
        then ds.dir
        else "${relRoot}/${ds.dir}";
    in
      lib.optionalAttrs (pd != null && pd.persist && relRoot != null) {
        directories =
          lib.mapAttrs' (_: ds:
            lib.nameValuePair (toHomeRelDir ds) {enable = lib.mkDefault true;})
          pd.datasets;
      };
  };
}
