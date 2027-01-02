# the kudzu fleet on this tailnet: its vines, built and deployed from here,
# and the list of crowns they route to. the fleet itself is ./fleet.nix
#
#   nix run .#kudzu-provision -- <vine> /dev/<card>   write a vine's card
#   deploy .#<vine>                                   push a vine's system
#
# a deploy gets in as root with one of the fleet's deploy keys, so ssh has to
# know which is yours:
#
#   Host vine-01 vine-01.local
#     User root
#     IdentityFile <your key>
#
# a crown is not built here. it takes this flake as an input and sets
# services.kudzu.fleet to its `fleet`
{
  description = "the kudzu fleet on this tailnet";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    kudzu = {
      url = "path:../kudzu";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { kudzu, deploy-rs, ... }:
    kudzu.lib.mkFleet {
      fleet = import ./fleet.nix;
      inherit deploy-rs;
    };
}
