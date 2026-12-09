{den, ...}: {
  den.aspects.zellij = {
    includes = [den.aspects.zellij.layouts.default];

    os = {pkgs, ...}: {
      environment.systemPackages = [pkgs.zellij];
    };

    homeManager = {
      programs.zellij.enable = true;
    };

    persist-user = {
      directories = {
        ".config/zellij".enable = true;
        ".cache/zellij".enable = true;
      };
    };
  };
}
