# extras for a runner that sits on a dev's desk: the work account gets in, and
# the runner can take a fixed address for a cable straight to a dev machine.
# a runner that leaves the house does not plug this in
{
  settings.kudzu-dev =
    { lib, ... }:
    {
      options.cableAddress = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "192.168.7.4/24";
        description = ''
          A fixed address beside dhcp, for a cable straight to a dev machine.
          Give that end an address on the same network.
        '';
      };
    };

  flake.modules.nixos.kudzu-dev =
    { config, lib, ... }:
    {
      systemd.network.networks."10-wired-dhcp".address = lib.mkIf (
        config.parts.kudzu-dev.cableAddress != null
      ) [ config.parts.kudzu-dev.cableAddress ];
    };
}
