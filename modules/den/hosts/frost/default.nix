{den, ...}: {
  den.hosts.aarch64-darwin.frost = {
    channel = "unstable";

    users.tux = {
      classes = ["homeManager"];
    };
  };

  den.aspects.frost = {
    includes = [
      den.aspects.home-manager
    ];

    darwin = {
      system.stateVersion = 7;
    };
  };
}
