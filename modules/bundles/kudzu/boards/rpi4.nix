# a runner on a raspberry pi 4b, booted from an sd card
{
  flake.modules.nixos.kudzu-board-rpi4 =
    {
      config,
      lib,
      modulesPath,
      ...
    }:
    {
      # u-boot + extlinux, firmware partition for the pi, ext4 root
      imports = [ (modulesPath + "/installer/sd-card/sd-image-aarch64.nix") ];

      nixpkgs.hostPlatform = "aarch64-linux";

      # initrd modules for the pi's storage, usb and display
      hardware.enableAllHardware = true;
      # that also pulls in all of linux-firmware. wired ethernet needs none
      hardware.enableRedistributableFirmware = lib.mkForce false;

      # the image profile turns zfs on
      boot.supportedFilesystems.zfs = lib.mkForce false;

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
