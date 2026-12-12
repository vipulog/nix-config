{den, ...}: {
  den.schema.host.includes = [
    den.batteries.hostname
    den.policies.host-persist
    den.policies.host-substituters
    den.policies.host-overlays
  ];
}
