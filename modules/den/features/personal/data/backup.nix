{den, ...}: {
  den.aspects.personal.data.backup = let
    sharedModule = {
      config,
      lib,
      ...
    }: let
      inherit (lib) mkOption types;
      cfg = config.personalBackup;
      pd = config.personalData;

      selectedDatasets = let
        base =
          if cfg.datasets == null
          then builtins.attrNames pd.datasets
          else cfg.datasets;
      in
        lib.subtractLists cfg.excludeDatasets base;

      backupDatasets = lib.getAttrs selectedDatasets pd.datasets;

      scopePattern = basePath: pattern: let
        base = lib.removeSuffix "/" basePath;
      in
        if lib.hasPrefix "/" pattern
        then "${base}${pattern}"
        else "${base}/**/${lib.removePrefix "**/" pattern}";

      excludesForDataset = ds:
        lib.pipe ds.excludeGroups [
          (lib.concatMap (g: pd.excludeGroups.${g}.patterns))
          (map (scopePattern ds.path))
        ];

      datasetExcludes = lib.pipe backupDatasets [
        lib.attrValues
        (lib.concatMap excludesForDataset)
        lib.unique
      ];
    in {
      options.personalBackup = {
        repository = mkOption {
          type = types.str;
          default = "b2:vipulog:personal-backup";
          description = "Restic repository URL for personal backups.";
        };

        datasets = mkOption {
          type = types.nullOr (types.listOf types.str);
          default = null;
          description = "Backed up dataset keys (null means all).";
        };

        excludeDatasets = mkOption {
          type = types.listOf types.str;
          default = [];
          description = "Excluded dataset keys.";
        };
      };

      config = {
        personalBackup.excludeDatasets = ["music"];

        services.restic.backups.personal-backup = {
          repository = lib.mkDefault cfg.repository;
          initialize = true;

          environmentFile = config.sops.templates.personal-backup-restic-b2-env.path;
          passwordFile = config.sops.secrets.personal-backup-restic-password.path;

          paths = lib.mapAttrsToList (_: ds: ds.path) backupDatasets;
          exclude = lib.concatLists [datasetExcludes [".stversions" ".stfolder"]];

          runCheck = true;

          extraBackupArgs = [
            "--exclude-if-present=.nobackup"
          ];

          pruneOpts = [
            "--keep-daily 7"
            "--keep-weekly 4"
            "--keep-monthly 12"
          ];

          timerConfig = {
            OnCalendar = "03:00";
            Persistent = true;
            RandomizedDelaySec = "30m";
          };
        };

        sops = {
          secrets = {
            personal-backup-b2-app-key-id = {};
            personal-backup-b2-app-key = {};
            personal-backup-restic-password = {};
          };

          templates.personal-backup-restic-b2-env.content = let
            inherit (config.sops) placeholder;
          in ''
            B2_ACCOUNT_ID=${placeholder.personal-backup-b2-app-key-id}
            B2_ACCOUNT_KEY=${placeholder.personal-backup-b2-app-key}
          '';
        };
      };
    };
  in {
    includes = [
      den.aspects.personal.data
      den.aspects.personal.secrets
    ];

    nixos = {
      imports = [sharedModule];
    };

    homeManager = {
      imports = [sharedModule];
    };

    persist-host = {
      directories = {
        "/var/cache/restic-backups-personal-backup" = {
          enable = true;
          mode = "0700";
        };
      };
    };

    persist-user = {
      directories = {
        ".cache/restic-backups-personal-backup" = {
          enable = true;
          mode = "0700";
        };
      };
    };
  };
}
