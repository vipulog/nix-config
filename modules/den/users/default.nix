{den, ...}: {
  den.schema.user = {
    includes = [
      den.policies.user-overlays-to-host
      den.policies.user-substituters-to-host
      den.policies.persist-user
    ];
  };
}
