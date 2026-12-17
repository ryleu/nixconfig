# development access to a runner: the account claude code and `deploy` log in
# as. key only, root without a password. loose on purpose while kudzu is being
# built. a runner that leaves the house does not plug this in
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
    let
      keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPn/d2gkRPiBxJbFC5PHdusFRH2hA0MpszwLl5xDIppb riley@ryleu.me"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID3ETWWGQPgH2cNSFvdyo6/kA9Xni/cebIEz8mXqqzYD riley.mclain@watts.ai"
      ];
    in
    {
      users.users.claude = {
        isNormalUser = true;
        description = "Claude Code";
        extraGroups = [ "wheel" ];
        openssh.authorizedKeys.keys = keys;
      };
      security.sudo.extraRules = [
        {
          users = [ "claude" ];
          commands = [
            {
              command = "ALL";
              options = [ "NOPASSWD" ];
            }
          ];
        }
      ];

      systemd.network.networks."10-wired-dhcp".address = lib.mkIf (
        config.parts.kudzu-dev.cableAddress != null
      ) [ config.parts.kudzu-dev.cableAddress ];
    };
}
