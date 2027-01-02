# hardware-specific config for monument: dell poweredge r730, xeon e5-2600,
# ssd boot drive, no gpu (the onboard matrox is only for the idrac console)
{ inputs, ... }:
{
  hosts.monument.modules = [
    (
      { modulesPath, ... }:
      {
        imports = [
          inputs.hardware.nixosModules.common-pc-ssd
          (modulesPath + "/installer/scan/not-detected.nix")
        ];

        boot = {
          kernelModules = [ "kvm-intel" ];

          # the boot ssd can hang off any of the three storage controllers an
          # r730 comes with
          initrd.availableKernelModules = [
            # onboard sata
            "ahci"
            # perc h330 / h730 raid controller
            "megaraid_sas"
            # hba330, or a perc flashed to it mode
            "mpt3sas"
            "ehci_pci"
            "xhci_pci"
            "usbhid"
            "usb_storage"
            "sd_mod"
          ];
        };

        nixpkgs.hostPlatform = "x86_64-linux";
        hardware.cpu.intel.updateMicrocode = true;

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
