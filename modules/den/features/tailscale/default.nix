{
  den.aspects.tailscale = {
    os = {
      services.tailscale.enable = true;
    };

    nixos = {
      services.tailscale.extraSetFlags = ["--ssh"];
      networking.firewall.trustedInterfaces = ["tailscale0"];
    };

    homeManager = {
      lib,
      pkgs,
      ...
    }: {
      home.packages = [pkgs.tailscale];
      services.trayscale.enable =
        lib.mkIf
        pkgs.stdenv.hostPlatform.isLinux
        true;
    };

    persist-host = {
      directories = {
        "/var/lib/tailscale".enable = true;
      };
    };
  };
}
