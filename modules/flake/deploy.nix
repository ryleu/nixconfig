# deploy-rs. push config to another host w rollback
#
#   deploy .#obelisk
#
# kudzu runners are not here. they deploy from ../../fleet
{
  inputs,
  config,
  lib,
  ...
}:
let
  # a deploy goes in over ssh, so to every host with sshd, plugged in itself
  # or by a bundle
  deployable = lib.filterAttrs (
    _: host:
    lib.elem "sshd" (
      config.helpers.withRequired (lib.attrNames (lib.filterAttrs (_: part: part != null) host.parts))
    )
  ) config.hosts;
  # a trellis takes root with the kudzu deploy key, so a deploy to one asks
  # for no password. the key is at this path on a machine that plugs in
  # kudzu-deploy-key
  trellis = host: host.parts.kudzu-trellis != null;

  # the nodes that are built for a system, so checking on one architecture
  # does not build another's under emulation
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
      "/run/secrets/kudzu-deploy-key"
      # TODO: the key from before the rotation, for machines that have not
      # been deployed since
      "-i"
      "/run/secrets/kudzu-deploy-key-old"
    ];
  };

in
{
  flake.deploy = {
    sshUser = "ryleu";
    user = "root";
    interactiveSudo = true;

    nodes = lib.mapAttrs (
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
      // lib.optionalAttrs (trellis host) asRoot
    ) deployable;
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
