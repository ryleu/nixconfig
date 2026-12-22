# kudzu: reach services on a tailnet from someone else's lan, through a small
# machine plugged in there
#
#   a trellis   serves sites over https, on the tailnet
#   a runner    sits on a lan and passes connections on to the trellises
#
# everything here is plain nixos modules and packages, and needs nothing but
# nixpkgs. each module has its own options under services.kudzu, and does
# nothing until one is set
#
# which machines there are, and what they agree on, is a fleet. it is not
# kept here: see ./fleet/options.nix for what goes in one
{
  description = "kudzu: tailnet services on other people's networks";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      everySystem =
        build:
        lib.genAttrs [
          "x86_64-linux"
          "aarch64-linux"
        ] (system: build nixpkgs.legacyPackages.${system});

      # one file each, with its own options under services.kudzu
      parts = {
        router = ./modules/router.nix;
        reporter = ./modules/reporter.nix;
        portal = ./modules/portal.nix;
        mdns = ./modules/mdns.nix;
        dns = ./modules/dns.nix;
        join = ./modules/join.nix;
        serve = ./modules/serve.nix;
        updater = ./modules/updater.nix;
        trellis-dns = ./modules/trellis-dns.nix;
      };
    in
    {
      nixosModules =
        parts
        // {
          # a whole side, filled in from services.kudzu.fleet
          runner = ./modules/runner.nix;
          trellis = ./modules/trellis.nix;

          # the rest of the system, for a machine that is only a runner
          appliance = ./modules/appliance.nix;
        }
        # a runner's hardware and its sd card image. one per machine
        // lib.mapAttrs' (name: lib.nameValuePair "board-${name}") (import ./boards);

      # builds a fleet's runners. see ./fleet
      lib.mkFleet = import ./fleet {
        inherit nixpkgs;
        inherit (self) nixosModules;
      };

      packages = everySystem (pkgs: import ./packages { inherit pkgs; });

      checks = everySystem (pkgs: {
        kudzu = import ./test {
          inherit pkgs;
          modules = self.nixosModules;
        };
        # a made-up fleet, to see that both sides still fit together
        kudzu-fleet = import ./test/fleet.nix {
          inherit pkgs nixpkgs;
          inherit (self) nixosModules;
          inherit (self.lib) mkFleet;
        };
      });
    };
}
