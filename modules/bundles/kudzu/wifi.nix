# a runner on wifi, for when there is no cable to hand. a real runner is
# wired. the network itself is not in the flake: kudzu-provision --wifi puts
# it on the card
#
# only knows the raspberry pi's wifi chip
{
  flake.modules.nixos.kudzu-wifi =
    { pkgs, ... }:
    {
      hardware.firmware = [ pkgs.raspberrypiWirelessFirmware ];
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
          DriverQuirks = {
            # the pi's wifi chip hangs on the WPA3 handshake. this makes iwd
            # use WPA2 on mixed WPA2/WPA3 networks
            SaeDisable = "brcmfmac";
            # power saving makes ssh and mdns laggy
            PowerSaveDisable = "brcmfmac";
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
    };
}
