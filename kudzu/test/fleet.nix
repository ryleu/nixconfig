# a made-up fleet with one of everything. nothing is built or booted: this
# only works out a vine's system and a crown's, which is enough to catch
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

    crowns.server = {
      address = "100.64.0.1";
      sites = {
        app.description = "An app for testing";
        # known to the fleet, and still only for the tailnet
        quiet.exposed = false;
      };
    };

    vines = {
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

  crown = nixpkgs.lib.nixosSystem {
    modules = [
      nixosModules.crown
      {
        nixpkgs.hostPlatform = "x86_64-linux";
        networking.hostName = "server";
        system.stateVersion = "26.11";
        boot.isContainer = true;

        services.kudzu = {
          inherit fleet;
          crown = {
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
    crown
  ];
in
pkgs.writeText "kudzu-fleet" (
  pkgs.lib.concatMapStrings (
    system: builtins.unsafeDiscardStringContext system.config.system.build.toplevel.drvPath + "\n"
  ) systems
)
