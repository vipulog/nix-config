{
  config,
  inputs,
  lib,
  self,
  ...
}: let
  mkDeployPkgs = pkgs:
    import pkgs.path {
      inherit (pkgs.stdenv.hostPlatform) system;

      overlays = [
        inputs.deploy-rs.overlays.default

        (_: super: {
          deploy-rs = {
            inherit (pkgs) deploy-rs;
            lib = super.deploy-rs.lib;
          };
        })
      ];
    };

  deployHosts = lib.pipe config.den.hosts [
    builtins.attrValues
    (map builtins.attrValues)
    lib.concatLists
    (builtins.filter (host: host.deploy.enable))
  ];

  mkNode = host: let
    d = host.deploy;
    cfg = lib.getAttrFromPath host.intoAttr self;
    deployPkgs = mkDeployPkgs cfg.pkgs;
    inherit (deployPkgs.deploy-rs.lib) activate;

    unsupportedClassErr = ''
      deploy-rs: host '${host.name}' has unsupported class '${host.class}'
    '';

    activateFn =
      if host.class == "nixos"
      then activate.nixos
      else if host.class == "darwin"
      then activate.darwin
      else throw unsupportedClassErr;

    baseNode = lib.filterAttrs (_: v: v != null && v != []) {
      inherit
        (d)
        hostname
        sshUser
        sshOpts
        remoteBuild
        fastConnection
        autoRollback
        magicRollback
        interactiveSudo
        sudo
        activationTimeout
        confirmTimeout
        tempPath
        groups
        ;

      profiles.system = lib.filterAttrs (_: v: v != null) {
        inherit (d) user;
        path = activateFn cfg;
      };
    };
  in
    lib.recursiveUpdate baseNode d.extraConfig;
in {
  readme.sections.den.sections.deploy = {
    title = "Remote Deployments (`deploy-rs`)";

    text = ''
      [`modules/den/hosts/deploy.nix`](modules/den/hosts/deploy.nix) extends
      `den.schema.host` with a `deploy` submodule (`enable ? false`,
      `hostname ? config.hostName`, `sshUser ? "root"`, `user ? "root"`,
      `remoteBuild ? true`, plus optional rollback, SSH, timeout, group, and
      `extraConfig` overrides).

      [`modules/deploy/default.nix`](modules/deploy/default.nix) collects every
      host with `deploy.enable = true` into `flake.deploy.nodes.<host>` (such
      as `glacier`) and applies `inputs.deploy-rs.overlays.default` with the
      `deploy-rs` package replaced by `pkgs.deploy-rs` from `nixpkgs` (keeping
      the flake's `deploy-rs.lib` while avoiding compiling Rust from source).
      Matching nodes for the current `system` also expose `deploy-schema` and
      `deploy-activate` under `checks.<system>`.
    '';
  };

  flake-file.inputs = {
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  flake.deploy.nodes = lib.listToAttrs (
    map (host: lib.nameValuePair host.name (mkNode host)) deployHosts
  );

  perSystem = {pkgs, ...}: let
    deployPkgs = mkDeployPkgs pkgs;
    inherit (pkgs.stdenv.hostPlatform) system;

    matchingNodes =
      lib.filterAttrs
      (_: node: node.profiles.system.path.system == system)
      (self.deploy.nodes or {});
  in {
    checks = lib.optionalAttrs (matchingNodes != {}) (
      deployPkgs.deploy-rs.lib.deployChecks (
        self.deploy // {nodes = matchingNodes;}
      )
    );
  };
}
