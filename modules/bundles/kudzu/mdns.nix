# answers for extra .local names on the lan, each with the machine's lan
# address. avahi already announces the machine's own name. these are names
# that are the same on every lan, like kudzu.local
#
# the publisher is wizardwatch's, from their kudzu branch
#
# a plain nixos module with its own options
{ inputs, ... }:
{
  flake.modules.nixos.kudzu-mdns =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.kudzu.mdns;
      packages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      options.services.kudzu.mdns.names = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "kudzu.local" ];
        description = "Names to answer for on the lan, besides the machine's own.";
      };

      config = lib.mkIf (cfg.names != [ ]) {
        assertions = [
          {
            assertion = !(lib.elem "${config.networking.hostName}.local" cfg.names);
            message = "kudzu: ${config.networking.hostName}.local is the machine's own name, which avahi already announces";
          }
        ];

        services.avahi = {
          enable = true;
          openFirewall = true;
          settings.publish = {
            disable-publishing = false;
            publish-addresses = true;
            disable-user-service-publishing = false;
          };
        };

        systemd.services = {
          # stays down after a crash otherwise, and every name with it
          avahi-daemon.serviceConfig = {
            Restart = "always";
            RestartSec = 1;
            # it refuses to start if this is left over from a crash, and is
            # not allowed to remove it
            ExecStartPre = "+${pkgs.coreutils}/bin/rm -f /run/avahi-daemon/pid";
          };
        }
        // lib.listToAttrs (
          map (
            name:
            lib.nameValuePair "kudzu-publish-${lib.removeSuffix ".local" name}" {
              description = "Publish ${name} on the LAN";
              wantedBy = [ "multi-user.target" ];
              after = [ "avahi-daemon.service" ];
              # not bindsTo, which would not come back after avahi does
              wants = [ "avahi-daemon.service" ];
              # the name can be taken or an address missing for any length of time
              startLimitIntervalSec = 0;
              serviceConfig = {
                ExecStart = "${lib.getExe packages.kudzu-publish} ${name}";
                Restart = "always";
                RestartSec = 1;
                DynamicUser = true;
                # avahi-publish crashes when a name is taken. don't fill the sd card
                LimitCORE = 0;
              };
            }
          ) cfg.names
        );
      };
    };
}
