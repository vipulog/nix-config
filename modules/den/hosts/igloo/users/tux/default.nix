{
  den,
  lib,
  ...
}: {
  den.aspects."tux@igloo" = {
    includes = [
      den.batteries.primary-user
      den.aspects.personal.secrets
      den.aspects.personal.data
      den.aspects.personal.data.sync
      den.aspects.tailscale
      den.aspects.niri-de
      den.aspects.podman
      den.aspects.distrobox
      den.aspects.waydroid
      den.aspects.zed-editor
      den.aspects.chromium
      den.aspects.firefox
      den.aspects.redirector
      den.aspects.kdeconnect
      den.aspects.gaming
      den.aspects.lutris
      den.aspects.vesktop
      den.aspects.oxidezap
    ];

    identities = {
      host,
      user,
      ...
    }: {
      id = "${user.name}@${host.name}";
      kind = "user";
      host = host.name;
      user = user.name;

      sshPublicKey =
        lib.strings.trim
        (builtins.readFile ./res/id_tux_igloo.pub);
    };

    syncthingPeers = {
      host,
      user,
      ...
    }: {
      name = "${user.name}@${host.name}";
      id = "56QERGR-JFANNUO-Q4RUWTF-W3QWMRT-54XRAHL-E2DEQRZ-LF727VM-F7IVRAQ";
    };

    user = {config, ...}: {
      hashedPasswordFile = config.sops.secrets.tux-password.path;
    };

    homeManager = {config, ...}: {
      sops = {
        secrets.github-mcp-pat.sopsFile = config.personalSecrets.sharedSopsFile;

        templates.github-mcp-env.content = ''
          GITHUB_PERSONAL_ACCESS_TOKEN=${config.sops.placeholder.github-mcp-pat}
        '';
      };

      mcp-servers.programs = {
        github.envFile = config.sops.templates.github-mcp-env.path;
      };

      wayland.windowManager = {
        niri.extraConfig = builtins.readFile ./res/niri.kdl;
      };

      programs.dank-material-shell = {
        session.desktopWidgetInstancePositions = {
          bongo_cat.eDP-1 = {
            anchorX = "end";
            anchorY = "end";
            height = 200;
            width = 200;
            x = 24;
            y = 24;
          };
        };
      };

      home.stateVersion = "26.05";
    };
  };
}
