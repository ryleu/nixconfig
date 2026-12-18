# extras for a runner that sits on a dev's desk: the work key gets in as
# kudzu, and the runner can take a fixed address for a cable straight to a
# dev machine.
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
      users.users.kudzu.openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID3ETWWGQPgH2cNSFvdyo6/kA9Xni/cebIEz8mXqqzYD riley.mclain@watts.ai"
      ];

      systemd.network.networks."10-wired-dhcp".address = lib.mkIf (
        config.parts.kudzu-dev.cableAddress != null
      ) [ config.parts.kudzu-dev.cableAddress ];
    };
}
