# hardware-specific config for obelisk: AM4, ryzen 5800X, rx7600xt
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
