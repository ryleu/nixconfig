# raspberry pi 4b. the development kudzu box
{
  hosts.cairn = {
    stateVersion = "26.11";

    parts = {
      kudzu = { };
      # temporary, until there is an ethernet cable. a kudzu box is wired only
      network.wifi = "iwd";
    };

    users = {
      ryleu.parts = { };
      wyleu.parts = { };
    };

    modules = [
      (
        { pkgs, ... }:
        {
          # temporary wifi, see above. the network itself is not in the flake:
          # put <ssid>.psk in /var/lib/iwd on the card after writing the image
          hardware.firmware = [ pkgs.raspberrypiWirelessFirmware ];
          hardware.wirelessRegulatoryDatabase = true;
          networking.wireless.iwd.settings.DriverQuirks = {
            # the pi's wifi chip hangs on the WPA3 handshake. this makes iwd
            # use WPA2 on mixed WPA2/WPA3 networks
            SaeDisable = "brcmfmac";
            # power saving makes ssh and mdns laggy
            PowerSaveDisable = "brcmfmac";
          };
          systemd.network.networks."20-wifi-dhcp" = {
            matchConfig.Type = "wlan";
            networkConfig = {
              DHCP = "yes";
              IPv6AcceptRA = true;
            };
          };
        }
      )
      {
        # a fixed address beside dhcp, for a cable straight to a dev machine
        # (give that end 192.168.7.x/24). survives reboots, unlike `ip addr add`
        systemd.network.networks."10-wired-dhcp".address = [ "192.168.7.4/24" ];
      }
      {
        # development access: the account claude code and `deploy .#cairn` log
        # in as. key only, root without a password. loose on purpose while
        # kudzu is being built; remove before a box leaves the house
        users.users.claude = {
          isNormalUser = true;
          description = "Claude Code";
          extraGroups = [ "wheel" ];
          openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPn/d2gkRPiBxJbFC5PHdusFRH2hA0MpszwLl5xDIppb riley@ryleu.me"
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID3ETWWGQPgH2cNSFvdyo6/kA9Xni/cebIEz8mXqqzYD riley.mclain@watts.ai"
          ];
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
      }
      {
        # the wyleu part has no key of its own
        users.users.wyleu.openssh.authorizedKeys.keys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID3ETWWGQPgH2cNSFvdyo6/kA9Xni/cebIEz8mXqqzYD riley.mclain@watts.ai"
        ];
      }
    ];
  };
}
