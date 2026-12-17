# <runner>-sd-image for every runner whose board boots from a card:
#
#   nix build .#runner-01-sd-image
#
# kudzu-provision builds and writes it for you
{ config, lib, ... }:
let
  runners = lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts;
  images = lib.filterAttrs (_: system: system.config.system.build ? sdImage) (
    lib.mapAttrs (name: _: config.flake.nixosConfigurations.${name}) runners
  );
in
{
  # always the runner's own architecture. listed under every system so
  # `nix build` finds it from an x86 machine, which builds it through binfmt
  # emulation
  perSystem.packages = lib.mapAttrs' (
    name: system: lib.nameValuePair "${name}-sd-image" system.config.system.build.sdImage
  ) images;
}
