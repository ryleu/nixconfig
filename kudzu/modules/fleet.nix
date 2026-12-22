# the fleet this machine is part of. the same on every runner and trellis in
# it. ../fleet/options.nix says what goes in one
{ lib, ... }:
{
  options.services.kudzu.fleet = lib.mkOption {
    type = lib.types.submodule ../fleet/options.nix;
    description = "The runners and trellises that work together, and what they agree on.";
  };
}
