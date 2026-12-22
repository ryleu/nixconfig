# a runner on a raspberry pi 4b
{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:
let
  wifi = config.networking.wireless.iwd.enable;
in
{
  # u-boot + extlinux, firmware partition for the pi, ext4 root
  imports = [
    ./sd-card.nix
    (modulesPath + "/installer/sd-card/sd-image-aarch64.nix")
  ];

  # the image profile turns zfs on
  boot.supportedFilesystems.zfs = lib.mkForce false;

  services.kudzu.board.wifi = true;
  hardware.firmware = lib.mkIf wifi [ pkgs.raspberrypiWirelessFirmware ];
  networking.wireless.iwd.settings.DriverQuirks = lib.mkIf wifi {
    # the pi's wifi chip hangs on the WPA3 handshake. this makes iwd use WPA2
    # on mixed WPA2/WPA3 networks
    SaeDisable = "brcmfmac";
    # power saving makes ssh and mdns laggy
    PowerSaveDisable = "brcmfmac";
  };
}
