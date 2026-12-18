# what every runner that boots from an sd card shares, whatever the board
{
  flake.modules.nixos.kudzu-sd-card =
    { config, lib, ... }:
    {
      nixpkgs.hostPlatform = "aarch64-linux";

      # initrd modules for storage, usb and display on the usual arm boards
      hardware.enableAllHardware = true;
      # that also pulls in all of linux-firmware. wired ethernet needs none
      hardware.enableRedistributableFirmware = lib.mkForce false;

      # kudzu-provision grows the root partition when it writes the card. this
      # does the same on every boot, for a card written some other way. the
      # image's own first-boot step runs once and did not grow the card when
      # it was tried
      sdImage.expandOnBoot = false;
      boot.growPartition = true;
      fileSystems."/" = {
        autoResize = true;
        # fewer writes to the card
        options = [ "noatime" ];
      };

      image.baseName = lib.mkForce config.networking.hostName;
      # compressing under emulation is slow
      sdImage.compressImage = false;
    };
}
