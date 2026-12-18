# deploy-rs. push config to another host w rollback
#
#   deploy .#obelisk
#   deploy .#runner-01
{
  inputs,
  config,
  lib,
  ...
}:
let
  deployable = lib.filterAttrs (_: host: host.parts.server != null) config.hosts;
  # kudzu runners are built here and pushed. a runner that is not on the
  # tailnet yet can be reached with `deploy .#<name> --hostname <name>.local`
  runners = config.helpers.kudzuRunners;

  # runners and trellises take root with the kudzu deploy key, so a deploy to
  # one asks for no password. the key is at this path on a machine that plugs
  # in kudzu-deploy-key
  kudzu = host: host.parts.kudzu-runner != null || host.parts.kudzu-trellis != null;

  # the nodes that are built for a system, so checking on x86 does not build
  # every arm runner under emulation
  nodesFor =
    system:
    lib.filterAttrs (
      name: _: config.flake.nixosConfigurations.${name}.pkgs.stdenv.hostPlatform.system == system
    ) config.flake.deploy.nodes;
  asRoot = {
    sshUser = "root";
    interactiveSudo = false;
    sshOpts = [
      "-i"
      "/run/agenix/kudzu-deploy-key"
    ];
  };

  # deploy-rs's activation helpers, using the deploy-rs binary nixpkgs already
  # has cached. building deploy-rs itself for arm under emulation takes ages
  cachedLib =
    system:
    (import inputs.nixpkgs {
      inherit system;
      overlays = [
        inputs.deploy-rs.overlays.default
        (_final: prev: {
          deploy-rs = {
            inherit (inputs.nixpkgs.legacyPackages.${system}) deploy-rs;
            inherit (prev.deploy-rs) lib;
          };
        })
      ];
    }).deploy-rs.lib;
in
{
  flake.deploy = {
    sshUser = "ryleu";
    user = "root";
    interactiveSudo = true;

    nodes =
      lib.mapAttrs (
        name: host:
        let
          system = config.flake.nixosConfigurations.${name};
        in
        {
          # magicdns
          hostname = name;
          profiles.system.path =
            inputs.deploy-rs.lib.${system.pkgs.stdenv.hostPlatform.system}.activate.nixos
              system;
        }
        // lib.optionalAttrs (kudzu host) asRoot
      ) deployable
      // lib.mapAttrs (
        name: host:
        let
          system = config.flake.nixosConfigurations.${name};
        in
        {
          # magicdns
          hostname = name;
          profiles.system.path = (cachedLib system.pkgs.stdenv.hostPlatform.system).activate.nixos system;
        }
        // lib.optionalAttrs (kudzu host) asRoot
      ) runners;
  };

  # make sure all deploy-rs nodes work with nix flake check
  perSystem =
    { system, ... }:
    {
      checks = lib.optionalAttrs (inputs.deploy-rs.lib ? ${system}) (
        inputs.deploy-rs.lib.${system}.deployChecks (config.flake.deploy // { nodes = nodesFor system; })
      );
    };

  # add the deploy command to dev devices
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      home.packages = [ inputs.deploy-rs.packages.${pkgs.stdenv.hostPlatform.system}.default ];
    };
}
