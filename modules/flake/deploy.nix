# deploy-rs. push config to another host w rollback
#
#   deploy .#obelisk
#   deploy .#cairn
{
  inputs,
  config,
  lib,
  ...
}:
let
  deployable = lib.filterAttrs (_: host: host.parts.server != null) config.hosts;
  # kudzu boxes are built here and pushed. they log in as the passwordless
  # `claude` account. a box that is not on the tailnet yet can be reached with
  # `deploy .#<name> --hostname <name>.local`
  boxes = lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts;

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
      ) deployable
      // lib.mapAttrs (
        name: _:
        let
          system = config.flake.nixosConfigurations.${name};
        in
        {
          # magicdns
          hostname = name;
          sshUser = "claude";
          interactiveSudo = false;
          profiles.system.path = (cachedLib system.pkgs.stdenv.hostPlatform.system).activate.nixos system;
        }
      ) boxes;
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
