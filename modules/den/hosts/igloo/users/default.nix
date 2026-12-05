{den, ...}: {
  den.aspects.igloo.provides.to-users = {
    includes = [
      den.aspects.ephemeral-host
      den.aspects.home-manager
      den.aspects.nur
    ];
  };
}
