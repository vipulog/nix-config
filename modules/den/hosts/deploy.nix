{lib, ...}: let
  nullable = type: lib.types.nullOr type;

  deploySubmodule = {hostConfig, ...}:
    lib.types.submodule {
      options = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to expose this host as a deploy-rs node.";
        };

        hostname = lib.mkOption {
          type = lib.types.str;
          default = hostConfig.hostName;
          defaultText = lib.literalExpression "config.hostName";
          description = "Target hostname or IP address for deploy-rs.";
        };

        sshUser = lib.mkOption {
          type = nullable lib.types.str;
          default = "root";
          description = "SSH user for connecting to the target host.";
        };

        user = lib.mkOption {
          type = nullable lib.types.str;
          default = "root";
          description = "Target user that activates the system profile.";
        };

        sshOpts = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Extra SSH options passed by deploy-rs.";
        };

        remoteBuild = lib.mkOption {
          type = nullable lib.types.bool;
          default = true;

          description = ''
            Whether to build the system closure on the target host.
          '';
        };

        fastConnection = lib.mkOption {
          type = nullable lib.types.bool;
          default = null;

          description = ''
            Whether to copy closures directly instead of substituting on the target.
          '';
        };

        autoRollback = lib.mkOption {
          type = nullable lib.types.bool;
          default = null;
          description = "Whether to roll back if profile activation fails.";
        };

        magicRollback = lib.mkOption {
          type = nullable lib.types.bool;
          default = null;

          description = ''
            Whether to roll back automatically if SSH confirmation is lost.
          '';
        };

        interactiveSudo = lib.mkOption {
          type = nullable lib.types.bool;
          default = null;
          description = "Whether to prompt for interactive sudo password.";
        };

        sudo = lib.mkOption {
          type = nullable lib.types.str;
          default = null;
          description = "Privilege escalation command prefix.";
        };

        activationTimeout = lib.mkOption {
          type = nullable lib.types.int;
          default = null;
          description = "Timeout in seconds for profile activation.";
        };

        confirmTimeout = lib.mkOption {
          type = nullable lib.types.int;
          default = null;
          description = "Timeout in seconds for magic rollback confirmation.";
        };

        tempPath = lib.mkOption {
          type = nullable lib.types.str;
          default = null;
          description = "Remote temporary directory used by deploy-rs.";
        };

        groups = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Optional deploy-rs groups for filtering deployments.";
        };

        extraConfig = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = {};

          description = ''
            Extra deploy-rs node attributes merged into the node definition.
          '';
        };
      };
    };
in {
  den.schema.host = {config, ...}: {
    options.deploy = lib.mkOption {
      type = deploySubmodule {hostConfig = config;};
      default = {};
      description = "deploy-rs node configuration for this host.";
    };
  };
}
