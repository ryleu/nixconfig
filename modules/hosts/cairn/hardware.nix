# hardware-specific config for cairn: raspberry pi 4b, booted from an SD card
#
# build the card image and write it:
#
#   nix build .#cairn-sd-image
#   sudo dd if=result/sd-image/cairn.img of=/dev/<card> bs=4M status=progress conv=fsync
#
# the root partition grows to fill the card as it boots
{ config, ... }:
{
  hosts.cairn.modules = [
    (
      { lib, modulesPath, ... }:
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

        # grow the root partition and filesystem on every boot. the image's own
        # first-boot step runs once and did not grow the card when it was tried
        sdImage.expandOnBoot = false;
        boot.growPartition = true;
        fileSystems."/".autoResize = true;

        image.baseName = lib.mkForce "cairn";
        # compressing under emulation is slow
        sdImage.compressImage = false;
      }
    )
  ];

  # always an aarch64 image. listed under every system so `nix build` finds it
  # from an x86 machine, which builds it through binfmt emulation
  perSystem.packages.cairn-sd-image =
    config.flake.nixosConfigurations.cairn.config.system.build.sdImage;
}
