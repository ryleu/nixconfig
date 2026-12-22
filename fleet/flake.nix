# the kudzu fleet on this tailnet: its runners, built and deployed from here,
# and the list of trellises they route to. the fleet itself is ./fleet.nix
#
#   nix run .#kudzu-provision -- <runner> /dev/<card>   write a runner's card
#   deploy .#<runner>                                   push a runner's system
#
# a deploy gets in as root with one of the fleet's deploy keys, so ssh has to
# know which is yours:
#
#   Host runner-01 runner-01.local
#     User root
#     IdentityFile <your key>
#
# a trellis is not built here. it takes this flake as an input and sets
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
