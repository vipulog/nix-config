{
  den,
  lib,
  ...
}: let
  inherit (den.lib.policy) pipe;
in {
  readme.sections.den.sections.syncthing-peers = {
    title = "Syncthing Peers (`syncthingPeers`)";

    text = ''
      [`modules/den/features/syncthing/`](modules/den/features/syncthing/)
      declares the `syncthingPeers` typed Den attribute for sharing Syncthing
      device declarations (`{ name, id }`) across fleets without coupling to
      `personalSync`:

      - **`den.policies.syncthing-peers`** (wired in
        [`modules/den/default.nix`](modules/den/default.nix)) runs for every
        declared host, hosted user, and standalone `den.homes` target,
        collecting `syncthingPeers` via `pipe.collectAll` (deduplicated with
        `lib.unique`).
      - **Emitter scope & naming**: host-level Syncthing emits
        `{ inherit (host) name; id = "..."; }` from `{ host, ... }`, hosted
        users emit `{ name = "''${user.name}@''${host.name}"; id = "..."; }`
        from `{ host, user, ... }`, and standalone `den.homes` emit
        `{ name = home.name; id = "..."; }` from `{ home, ... }`.
    '';
  };

  den = {
    attributes.syncthingPeers = {
      description = "Syncthing peer device declarations.";

      type = lib.types.submodule {
        options = {
          name = lib.mkOption {
            type = lib.types.str;
            description = "Unique Syncthing peer device name.";
          };

          id = lib.mkOption {
            type = lib.types.str;
            description = "Syncthing device ID.";
          };
        };
      };
    };

    policies.syncthing-peers = _: [
      (pipe.from "syncthingPeers" [
        (pipe.collectAll ({host, ...}: host ? name))
        (pipe.collectAll ({user, ...}: user ? name))
        (pipe.collectAll ({home, ...}: home ? name))
        (pipe.for lib.unique)
      ])
    ];

    aspects.syncthing = {
      nixos = {
        services.syncthing.enable = true;
      };

      homeManager = {
        services.syncthing.enable = true;
      };

      persist-host = {
        directories = {
          "/var/lib/syncthing" = {
            enable = lib.mkDefault true;
            user = "syncthing";
            group = "syncthing";
            mode = "0700";
          };
        };
      };

      persist-user = {
        directories = {
          ".config/syncthing".enable = true;
        };
      };
    };
  };
}
