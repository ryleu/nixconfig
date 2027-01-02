# serves the installer to machines on the lan that boot from the network, so
# a machine with no working system and nobody near it can be reinstalled
#
#   parts.lights-out.netboot.address = "192.168.1.5";
#
# the lan keeps its own dhcp server. this answers beside it, and only tells a
# machine that is network booting where its boot file is (proxy dhcp). the
# machine fetches ipxe over tftp, and ipxe fetches the installer over http
#
# any uefi x86 machine on the lan that network boots gets the installer. it
# changes nothing until someone runs `host-install`
#
# the machine has to network boot over uefi, with secure boot off, as ipxe is
# not signed. from a dell idrac, for the next boot only:
#
#   racadm set BIOS.SysSecurity.SecureBoot Disabled
#   racadm jobqueue create BIOS.Setup.1-1
#   racadm set iDRAC.ServerBoot.FirstBootDevice PXE
#   racadm set iDRAC.ServerBoot.BootOnce Enabled
#   racadm serveraction powercycle
#
# the installer is then on the machine's serial port and screen, and takes
# ryleu's key over ssh as root
{ inputs, config, ... }:
let
  installer = config.flake.packages.x86_64-linux.installer-netboot;
  # the machines that boot are x86, whatever this machine is
  x86 = inputs.nixpkgs.legacyPackages.x86_64-linux;
in
{
  settings.lights-out =
    { lib, ... }:
    {
      options.netboot = {
        address = lib.mkOption {
          type = lib.types.str;
          example = "192.168.1.5";
          description = ''
            This machine's address on the lan it serves. It is built in to
            the boot file, so the lan's dhcp server has to always hand this
            machine the same one.
          '';
        };
        httpPort = lib.mkOption {
          type = lib.types.port;
          default = 8069;
          description = "Port the installer is fetched from.";
        };
      };
    };

  flake.modules.nixos.lights-out =
    { config, pkgs, ... }:
    let
      inherit (config.parts.lights-out.netboot) address httpPort;

      # ipxe that goes straight to the installer
      ipxe = x86.ipxe.override {
        embedScript = x86.writeText "netboot-installer.ipxe" ''
          #!ipxe
          dhcp
          chain http://${address}:${toString httpPort}/netboot.ipxe
        '';
      };

      tftpRoot = x86.linkFarm "netboot-tftp" {
        "ipxe.efi" = "${ipxe}/ipxe.efi";
        # the name some pxe firmware asks for instead
        "ipxe.efi.0" = "${ipxe}/ipxe.efi";
      };

      dnsmasqConf = pkgs.writeText "netboot-dnsmasq.conf" ''
        # no dns
        port=0
        log-dhcp

        # answer beside the lan's own dhcp server, on the network this
        # address is in, and hand out no addresses
        dhcp-range=${address},proxy

        # uefi x86 only, both of the names it goes by
        pxe-service=x86-64_EFI,"nixconfig installer",ipxe.efi
        pxe-service=BC_EFI,"nixconfig installer",ipxe.efi

        enable-tftp
        tftp-root=${tftpRoot}
        # everything on port 69, the one port the firewall opens for it
        tftp-single-port
      '';
    in
    {
      # a dnsmasq of its own, that only does this
      systemd.services.netboot-dhcp = {
        description = "Proxy DHCP and TFTP for network booting the installer";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig = {
          ExecStart = "${pkgs.dnsmasq}/bin/dnsmasq --keep-in-foreground --conf-file=${dnsmasqConf}";
          Restart = "on-failure";
          RestartSec = 5;
          DynamicUser = true;
          AmbientCapabilities = [
            "CAP_NET_BIND_SERVICE"
            "CAP_NET_RAW"
            "CAP_NET_ADMIN"
          ];
        };
      };

      services.static-web-server = {
        enable = true;
        listen = "[::]:${toString httpPort}";
        root = installer;
      };

      networking.firewall = {
        allowedUDPPorts = [
          # dhcp
          67
          # tftp
          69
          # pxe, where a machine asks for its boot file
          4011
        ];
        allowedTCPPorts = [ httpPort ];
      };
    };
}
