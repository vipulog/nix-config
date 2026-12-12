{den, ...}: {
  den.schema.host.includes = [
    den.batteries.hostname
    den.policies.persist-host
    den.policies.nix-substituters
    den.policies.nixpkgs-overlays
  ];
}
