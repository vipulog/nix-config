{
  den.aspects.glacier.paperless = {
    nixos = {
      config,
      lib,
      ...
    }: let
      svc = config.glacier.services.paperless;
      docs = config.personalData.datasets.documents;
    in {
      glacier.services.paperless = {
        subdomain = "docs";
        port = 28981;

        proxy.extraConfig = ''
          proxy_request_buffering off;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          send_timeout 600s;
        '';

        homepage = {
          group = "Your data";
          order = 40;
          title = "Paperless";
          icon = "paperless-ngx.svg";
          description = "Document Archive";
        };
      };

      services.paperless = {
        enable = true;
        address = svc.host;
        inherit (svc) port;
        domain = svc.fqdn;
        dataDir = "/srv/paperless";

        settings = {
          PAPERLESS_ALLOWED_HOSTS = svc.host;
          PAPERLESS_FILENAME_FORMAT = "{{ title }}";
          PAPERLESS_ARCHIVE_FILE_GENERATION = "always";
          PAPERLESS_AI_ENABLED = true;
          PAPERLESS_AI_LLM_EMBEDDING_BACKEND = "huggingface";
        };
      };

      users.users = {
        paperless.extraGroups = [
          "synced"
          docs.posixGroup
        ];
      };

      systemd.services = {
        paperless-task-queue.serviceConfig = {
          UMask = lib.mkForce "0007";
          MemoryDenyWriteExecute = lib.mkForce false;
        };

        paperless-web.serviceConfig = {
          MemoryDenyWriteExecute = lib.mkForce false;
        };
      };

      fileSystems."/srv/paperless/media/documents/archive" = {
        device = "${docs.path}/Paperless";
        fsType = "none";

        options = [
          "bind"
          "nofail"
          "x-systemd.after=systemd-tmpfiles-setup.service"
          "x-systemd.before=paperless-scheduler.service"
        ];
      };

      systemd.tmpfiles.rules = [
        "d /srv/paperless 0700 paperless paperless -"
        "d /srv/paperless/media 0700 paperless paperless -"
        "d /srv/paperless/media/documents 0700 paperless paperless -"
        "d /srv/paperless/media/documents/originals 0700 paperless paperless -"
        "d /srv/paperless/media/documents/thumbnails 0700 paperless paperless -"
        "d ${docs.path}/Paperless 2770 paperless ${docs.posixGroup} -"
      ];
    };

    persist-host = {
      directories = {
        "/var/cache/paperless" = {
          enable = true;
          user = "paperless";
          group = "paperless";
          mode = "0700";
        };
      };
    };
  };
}
