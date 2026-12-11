{den, ...}: {
  den.aspects."tux@frost" = {
    includes = [
      den.batteries.primary-user
    ];

    homeManager = {
      home.stateVersion = "26.05";
    };
  };
}
