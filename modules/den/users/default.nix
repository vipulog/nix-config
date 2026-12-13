{den, ...}: {
  den.schema.user = {
    includes = [
      den.policies.user-persist
      den.policies.user-substituters
      den.policies.user-host-overlays
      den.policies.user-home-overlays
    ];
  };
}
