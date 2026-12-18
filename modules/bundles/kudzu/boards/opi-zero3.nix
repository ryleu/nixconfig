# a runner on an orange pi zero 3 (allwinner h618). wired ethernet only: the
# board's wifi chip has no driver in the kernel
#
# not booted on a real board yet
{
  requires.kudzu-board-opi-zero3 = [ "kudzu-sd-card" ];

  flake.modules.nixos.kudzu-board-opi-zero3 =
    {
      config,
      pkgs,
      modulesPath,
      ...
    }:
    {
      # the plain sd image: a small unused first partition, then an ext4 root
      imports = [ (modulesPath + "/installer/sd-card/sd-image.nix") ];

      # u-boot reads /boot/extlinux/extlinux.conf off the root partition
      boot.loader.grub.enable = false;
      boot.loader.generic-extlinux-compatible.enable = true;

      hardware.deviceTree.name = "allwinner/sun50i-h618-orangepi-zero3.dtb";

      # the three pins beside the usb-c port
      boot.kernelParams = [
        "console=ttyS0,115200n8"
        "console=tty0"
      ];

      sdImage = {
        # the pi keeps its firmware in the first partition. this board has
        # nothing to put there
        populateFirmwareCommands = "";
        populateRootCommands = ''
          mkdir -p ./files/boot
          ${config.boot.loader.generic-extlinux-compatible.populateCmd} -c ${config.system.build.toplevel} -d ./files/boot
        '';
        # the board's boot rom looks for u-boot 8k into the card, in the gap
        # before the first partition
        postBuildCommands = ''
          dd if=${pkgs.ubootOrangePiZero3}/u-boot-sunxi-with-spl.bin of=$img bs=1k seek=8 conv=notrunc
        '';
      };
    };
}
