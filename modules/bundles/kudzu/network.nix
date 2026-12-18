# ethernet only, on whatever address the LAN hands out
{ config, ... }:
let
  inherit (config.helpers) kudzuDeployKey;
in
{
  flake.modules.nixos.kudzu-runner = {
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
      };
      wait-online.anyInterface = true;
    };

    # joined on first boot by kudzu-join
    services.tailscale.enable = true;

    # announce <hostname>.local so the runner can be found on a LAN before it
    # has joined the tailnet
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
        # root gets in with a key only, and only `deploy` has one
        PermitRootLogin = "prohibit-password";
      };
    };
    users.users.root.openssh.authorizedKeys.keys = [ kudzuDeployKey ];
  };
}
