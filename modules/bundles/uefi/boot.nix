# lanzaboote is systemd-boot signed for secureboot
{ inputs, ... }:
{
  flake.modules.nixos.uefi =
    { pkgs, ... }:
    {
      imports = [
        inputs.lanzaboote.nixosModules.lanzaboote
      ];

      boot = {
        lanzaboote = {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
          autoGenerateKeys.enable = true;
        };

        loader = {
          efi.canTouchEfiVariables = true;
          # hold space for timeout
          timeout = 0;
        };
      };

      environment.systemPackages = [ pkgs.sbctl ];
    };
}
