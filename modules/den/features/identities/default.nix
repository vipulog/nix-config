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
      declares the `identities` Den quirk for sharing public entity metadata
      (such as SSH public keys) across scopes without cross-host path imports:

      - **`den.policies.identities`** (wired in
        [`modules/den/default.nix`](modules/den/default.nix)) runs for every
        declared host, hosted user, and standalone `den.homes` target,
        collecting `identities` across all declared hosts, hosted users, and
        standalone `den.homes` targets via `pipe.collectAll` (deduplicated with
        `lib.unique`).
    '';
  };

  den = {
    quirks.identities.description = "Public entity identities.";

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
