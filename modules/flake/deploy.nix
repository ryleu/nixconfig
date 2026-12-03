# deploy-rs. push config to another host w rollback
#
#   deploy .#obelisk
{
  inputs,
  config,
  lib,
  ...
}:
let
  deployable = lib.filterAttrs (_: host: host.parts.server != null) config.hosts;
in
{
  flake.deploy = {
    sshUser = "ryleu";
    user = "root";
    interactiveSudo = true;

    nodes = lib.mapAttrs (
      name: _:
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
    ) deployable;
  };

  # make sure all deploy-rs nodes work with nix flake check
  perSystem =
    { system, ... }:
    {
      checks = lib.optionalAttrs (inputs.deploy-rs.lib ? ${system}) (
        inputs.deploy-rs.lib.${system}.deployChecks config.flake.deploy
      );
    };

  # add the deploy command to dev devices
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      home.packages = [ inputs.deploy-rs.packages.${pkgs.stdenv.hostPlatform.system}.default ];
    };
}
