# a made-up fleet with one of everything. nothing is built or booted: this
# only works out a runner's system and a trellis's, which is enough to catch
# a module that no longer fits the fleet
#
#   nix build .#checks.x86_64-linux.kudzu-fleet
{
  pkgs,
  nixpkgs,
  nixosModules,
  mkFleet,
}:
let
  fleet = {
    domain = "kudzu.test";
    tailnet = "example.ts.net";
    deployKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGFrZWZha2VmYWtlZmFrZWZha2VmYWtlZmFrZWZha2Vm test"
    ];

    trellises.server = {
      address = "100.64.0.1";
      sites = {
        app.description = "An app for testing";
        # known to the fleet, and still only for the tailnet
        quiet.exposed = false;
      };
    };

    runners = {
      pi = {
        board = "rpi4";
        stateVersion = "26.11";
        wifi = true;
        cableAddress = "192.168.7.4/24";
      };
      orange = {
        board = "opi-zero3";
        stateVersion = "26.11";
      };
    };
  };

  built = mkFleet { inherit fleet; };

  trellis = nixpkgs.lib.nixosSystem {
    modules = [
      nixosModules.trellis
      {
        nixpkgs.hostPlatform = "x86_64-linux";
        networking.hostName = "server";
        system.stateVersion = "26.11";
        boot.isContainer = true;

        services.kudzu = {
          inherit fleet;
          trellis = {
            enable = true;
            environmentFile = "/run/keys/cloudflare";
            sites = {
              app.upstream = "localhost:8000";
              quiet.upstream = "localhost:8001";
              # not in the fleet at all
              private.upstream = "localhost:8002";
            };
          };
        };
      }
    ];
  };

  systems = [
    built.nixosConfigurations.pi
    built.nixosConfigurations.orange
    trellis
  ];
in
pkgs.writeText "kudzu-fleet" (
  pkgs.lib.concatMapStrings (
    system: builtins.unsafeDiscardStringContext system.config.system.build.toplevel.drvPath + "\n"
  ) systems
)
