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
  # kudzu runners are built here and pushed. one with kudzu-dev plugged in
  # takes the passwordless `claude` account, any other asks for ryleu's
  # password like a server. a runner that is not on the tailnet yet can be
  # reached with `deploy .#<name> --hostname <name>.local`
  runners = lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts;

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
        name: host:
        let
          system = config.flake.nixosConfigurations.${name};
        in
        {
          # magicdns
          hostname = name;
          profiles.system.path = (cachedLib system.pkgs.stdenv.hostPlatform.system).activate.nixos system;
        }
        // lib.optionalAttrs (host.parts.kudzu-dev != null) {
          sshUser = "claude";
          interactiveSudo = false;
        }
      ) runners;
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
