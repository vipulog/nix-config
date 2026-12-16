{
  den,
  lib,
  ...
}: let
  inherit (den.lib.policy) pipe;
in {
  readme.sections.den.sections.identities = {
    title = "Entity Identities (`identities`)";

    text = ''
      [`modules/den/features/identities/`](modules/den/features/identities/)
      declares the `identities` typed Den attribute for sharing public entity
      metadata (such as SSH public keys) across scopes without cross-host path
      imports:

      - **`den.policies.identities`** (wired in
        [`modules/den/default.nix`](modules/den/default.nix)) runs for every
        declared host, hosted user, and standalone `den.homes` target,
        collecting `identities` across all declared hosts, hosted users, and
        standalone `den.homes` targets via `pipe.collectAll` (deduplicated with
        `lib.unique`).
    '';
  };

  den = {
    attributes.identities = {
      description = "Public entity identities.";

      type = lib.types.submodule {
        options = {
          id = lib.mkOption {
            type = lib.types.str;
            example = "tux@igloo";
            description = "Unique identifier for the entity.";
          };

          kind = lib.mkOption {
            type = lib.types.enum ["host" "user" "home"];
            description = "Entity scope kind that emitted this identity.";
          };

          host = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Host name associated with this identity, if any.";
          };

          user = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "User name associated with this identity, if any.";
          };

          sshPublicKey = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "SSH public key for this identity, if any.";
          };
        };
      };
    };

    policies.identities = _: [
      (pipe.from "identities" [
        (pipe.collectAll ({host, ...}: host ? name))
        (pipe.collectAll ({user, ...}: user ? name))
        (pipe.collectAll ({home, ...}: home ? name))
        (pipe.for lib.unique)
      ])
    ];
  };
}
