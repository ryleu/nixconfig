# the fleet this machine is part of. the same on every vine and crown in
# it. ../fleet/options.nix says what goes in one
{ lib, ... }:
{
  options.services.kudzu.fleet = lib.mkOption {
    type = lib.types.submodule ../fleet/options.nix;
    description = "The vines and crowns that work together, and what they agree on.";
  };
}
