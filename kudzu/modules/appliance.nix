# the whole of a runner's system besides kudzu itself: a small headless
# machine that sits on someone else's lan and on the tailnet, and takes
# nothing but deploys. for a runner that is only a runner
#
# wired, on whatever address the lan hands out. wifi is for when there is no
# cable to hand
{ config, lib, ... }:
let
  cfg = config.services.kudzu.appliance;
  inherit (config.services.kudzu) fleet board;
in
{
  imports = [
    ./fleet.nix
    ../boards/options.nix
  ];

  options.services.kudzu.appliance = {
    wifi = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Join a wifi network. The network itself is not in the configuration:
        kudzu-provision --wifi puts it on the card.
      '';
    };
    cableAddress = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "192.168.7.4/24";
      description = ''
        A fixed address beside dhcp, for a cable straight to a dev machine.
        Give that end an address on the same network.
      '';
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = cfg.wifi -> board.wifi;
          message = "kudzu: ${config.networking.hostName} is set to use wifi, and its board has no wifi chip that works";
        }
      ];

      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        connect-timeout = 5;
        fallback = true;

        # flush what a deploy copies in to the card as it goes, so a power cut
        # part way through does not leave empty files in the store
        fsync-store-paths = true;
      };

      # accounts come from the configuration only, and there are none to log
      # in with but root, which takes the fleet's deploy keys and nothing else
      users.mutableUsers = false;

      # nobody reads the manual on the runner
      documentation.enable = false;

      zramSwap.enable = true;

      networking = {
        useDHCP = false;
        firewall.enable = true;
        firewall.trustedInterfaces = [ "tailscale0" ];
      };

      systemd.network = {
        enable = true;
        networks."10-wired-dhcp" = {
          matchConfig.Type = "ether";
          networkConfig = {
            DHCP = "yes";
            IPv6AcceptRA = true;
          };
          address = lib.mkIf (cfg.cableAddress != null) [ cfg.cableAddress ];
        };
        wait-online.anyInterface = true;
      };

      # joined on first boot by kudzu-join
      services.tailscale.enable = true;

      # announce <hostname>.local so the runner can be found on a lan before
      # it has joined the tailnet
      services.avahi = {
        enable = true;
        nssmdns4 = true;
        openFirewall = true;
        settings.publish = {
          disable-publishing = false;
          publish-addresses = true;
        };
      };

      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          # root gets in with a key only
          PermitRootLogin = "prohibit-password";
        };
      };
      users.users.root.openssh.authorizedKeys.keys = fleet.deployKeys;
    }

    # the board brings the firmware and quirks for its own chip
    (lib.mkIf cfg.wifi {
      hardware.wirelessRegulatoryDatabase = true;

      networking.wireless.iwd = {
        enable = true;
        settings = {
          IPv6.Enabled = true;
          Settings = {
            AutoConnect = true;
            # fixes some issues with wpa2
            ControlPortOverNL80211 = false;
          };
        };
      };

      systemd.network.networks."20-wifi-dhcp" = {
        matchConfig.Type = "wlan";
        networkConfig = {
          DHCP = "yes";
          IPv6AcceptRA = true;
        };
      };
    })
  ];
}
