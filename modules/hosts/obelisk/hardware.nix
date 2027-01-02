# hardware-specific config for obelisk: AM4, ryzen 5800X, rtx 3050 6GB
{ inputs, ... }:
{
  hosts.obelisk.modules = [
    (
      { modulesPath, ... }:
      {
        imports = [
          inputs.hardware.nixosModules.common-pc-ssd
          (modulesPath + "/installer/scan/not-detected.nix")
        ];

        # results of rectangle's hardware scan from nixos-generate-config
        boot = {
          kernelModules = [ "kvm-amd" ];

          # memory between 0x4c75da000 and 0x4c7c17000 gives back bits wrong
          # (12, 14 and 47), which crashed whatever was put there: amp,
          # minecraft, fwupd. this keeps the kernel off the 256M around it.
          # TODO: drop when the bad stick is replaced
          kernelParams = [ "memmap=0x10000000$0x4c0000000" ];

          initrd.availableKernelModules = [
            "nvme"
            "xhci_pci"
            "ahci"
            "usbhid"
            "sd_mod"
          ];
        };

        nixpkgs.hostPlatform = "x86_64-linux";
        hardware.cpu.amd.updateMicrocode = true;

        # nvidia's driver (does not imply xserver)
        services.xserver.videoDrivers = [ "nvidia" ];
        hardware.graphics.enable = true;
        hardware.nvidia = {
          # yippie foss
          open = true;
          # no display
          nvidiaPersistenced = true;
          nvidiaSettings = false;
        };

        # lets containers use the card via podman run --device nvidia.com/gpu=all
        hardware.nvidia-container-toolkit.enable = true;

        # a server never sleeps
        systemd.targets = {
          sleep.enable = false;
          suspend.enable = false;
          hibernate.enable = false;
          hybrid-sleep.enable = false;
        };
      }
    )
  ];
}
