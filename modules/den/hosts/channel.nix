{inputs, ...}: {
  readme.sections.den.sections.channel = {
    title = "Per-Host Channels";

    text = ''
      [`modules/den/hosts/channel.nix`](modules/den/hosts/channel.nix) extends
      `den.schema.host` with a `channel` option (`"unstable"` default, or
      `"stable"`). Setting `channel` on a host atomically switches both
      `instantiate` (`nixosSystem` / `darwinSystem`) and `home-manager.module`
      to the matching nixpkgs, nix-darwin, and home-manager inputs via
      `lib.mkDefault`. Standalone `den.homes` targets do not read `channel`
      and always use the default (`unstable`) `nixpkgs` and `home-manager`
      inputs.
    '';
  };

  den.schema.host = {
    config,
    lib,
    ...
  }: let
    channels = {
      stable = {
        nixosSystem = inputs.nixpkgs-stable.lib.nixosSystem;
        darwinSystem = inputs.nix-darwin-stable.lib.darwinSystem;

        hmModule = {
          nixos = inputs.home-manager-stable.nixosModules.home-manager;
          darwin = inputs.home-manager-stable.darwinModules.home-manager;
        };
      };

      unstable = {
        nixosSystem = inputs.nixpkgs.lib.nixosSystem;
        darwinSystem = inputs.nix-darwin.lib.darwinSystem;

        hmModule = {
          nixos = inputs.home-manager.nixosModules.home-manager;
          darwin = inputs.home-manager.darwinModules.home-manager;
        };
      };
    };
  in {
    options.channel = lib.mkOption {
      type = lib.types.enum (builtins.attrNames channels);
      default = "unstable";
      description = "Channel / package set source for this host.";
    };

    config = {
      instantiate = lib.mkDefault (
        if config.class == "darwin"
        then channels.${config.channel}.darwinSystem
        else channels.${config.channel}.nixosSystem
      );

      home-manager.module = lib.mkDefault (
        if config.class == "darwin"
        then channels.${config.channel}.hmModule.darwin
        else channels.${config.channel}.hmModule.nixos
      );
    };
  };
}
