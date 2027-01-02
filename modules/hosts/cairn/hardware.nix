# hardware-specific config for cairn: raspberry pi 4b, booting from an sd
# card. the same way kudzu's runners do it, in kudzu/boards
{
  hosts.cairn.modules = [
    (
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

        # initrd modules for storage, usb and display on the usual arm boards
        hardware.enableAllHardware = true;
        # that also pulls in all of linux-firmware. wired ethernet needs none
        hardware.enableRedistributableFirmware = lib.mkForce false;

        # the image profile turns zfs on
        boot.supportedFilesystems.zfs = lib.mkForce false;

        # grow the root partition to fill the card, on every boot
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

        # flush what a deploy copies in to the card as it goes, so a power cut
        # part way through does not leave empty files in the store
        nix.settings.fsync-store-paths = true;
      }
    )
  ];
}
