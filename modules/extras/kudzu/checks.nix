# kudzu itself is the flake in ../../../kudzu: packages, nixos modules and
# tests that know nothing about these machines. while it lives in this
# repository, `nix flake check` here runs its tests too
#
# the runners are not here either. they are built from ../../../fleet
{ inputs, ... }:
{
  perSystem =
    { system, ... }:
    {
      checks = inputs.kudzu.checks.${system} or { };
    };
}
