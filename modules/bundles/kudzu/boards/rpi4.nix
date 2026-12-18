# a runner on a raspberry pi 4b
{
  requires.kudzu-board-rpi4 = [ "kudzu-sd-card" ];

  flake.modules.nixos.kudzu-board-rpi4 =
    { lib, modulesPath, ... }:
    {
      # u-boot + extlinux, firmware partition for the pi, ext4 root
      imports = [ (modulesPath + "/installer/sd-card/sd-image-aarch64.nix") ];

      # the image profile turns zfs on
      boot.supportedFilesystems.zfs = lib.mkForce false;
    };
}
