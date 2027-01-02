# turns a fleet into everything that is built from one: each vine's system
# and sd card image, and the nodes to deploy them to
#
#   kudzu.lib.mkFleet {
#     fleet = import ./fleet.nix;      # what ./options.nix describes
#     deploy-rs = inputs.deploy-rs;    # leave out for no deploy nodes
#     modules = [ ];                   # more for every vine
#   }
#
# gives { fleet, nixosConfigurations, packages, deploy }. a crown is not
# built here: it is somebody's server, with a configuration of its own, that
# sets services.kudzu.fleet to the same fleet
{ nixpkgs, nixosModules }:
{
  fleet,
  deploy-rs ? null,
  modules ? [ ],
}:
let
  inherit (nixpkgs) lib;
  boards = import ../boards;

  # checked and with its defaults filled in, to read here. the machines get
  # the fleet as it was written and check it again themselves
  cfg =
    (lib.evalModules {
      modules = [
        ./options.nix
        fleet
      ];
    }).config;

  system =
    name: vine:
    lib.nixosSystem {
      modules = [
        nixosModules.vine
        nixosModules.appliance
        boards.${vine.board}
        {
          networking.hostName = name;
          system.stateVersion = vine.stateVersion;
          services.kudzu = {
            inherit fleet;
            vine.enable = true;
            appliance = { inherit (vine) wifi cableAddress; };
          };
        }
      ]
      ++ modules;
    };

  systems = lib.mapAttrs system cfg.vines;
  images = lib.filterAttrs (_: vine: vine.config.system.build ? sdImage) systems;

  # deploy-rs's activation helpers, using the deploy-rs binary nixpkgs already
  # has cached. building deploy-rs itself for arm under emulation takes ages
  activate =
    system:
    (import nixpkgs {
      inherit system;
      overlays = [
        deploy-rs.overlays.default
        (_final: prev: {
          deploy-rs = {
            inherit (nixpkgs.legacyPackages.${system}) deploy-rs;
            inherit (prev.deploy-rs) lib;
          };
        })
      ];
    }).deploy-rs.lib.activate.nixos;
in
{
  inherit fleet;

  nixosConfigurations = systems;

  # kudzu's own programs, and <vine>-sd-image for every vine whose board
  # boots from a card. an image is always for the vine's own architecture.
  # it is listed under every system so `nix build` finds it from an x86
  # machine, which builds it through binfmt emulation
  packages = lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
    system:
    import ../packages { pkgs = nixpkgs.legacyPackages.${system}; }
    // lib.mapAttrs' (
      name: vine: lib.nameValuePair "${name}-sd-image" vine.config.system.build.sdImage
    ) images
  );

  # as root, with one of the fleet's deploy keys. which key is up to the ssh
  # configuration of whoever deploys. a vine that is not on the tailnet yet
  # can be reached with `deploy .#<name> --hostname <name>.local`
  deploy.nodes = lib.optionalAttrs (deploy-rs != null) (
    lib.mapAttrs (name: vine: {
      # magicdns
      hostname = name;
      sshUser = "root";
      user = "root";
      profiles.system.path = activate vine.pkgs.stdenv.hostPlatform.system vine;
    }) systems
  );
}
