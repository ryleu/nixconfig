# the pi that looks after monument: its serial console, and the installer for
# when monument has to be reinstalled. a raspberry pi 4b
#
# write its card with:
#
#   nix build .#nixosConfigurations.cairn.config.system.build.sdImage
#   sudo dd if=result/sd-image/cairn.img of=/dev/<card> bs=4M status=progress
#
# then `deploy .#cairn`
{
  hosts.cairn = {
    stateVersion = "26.11";

    parts = {
      base = { };

      session.kind = "none";
      network = {
        stack = "networkd";
        wifi = "none";
      };

      lights-out = {
        # the router has to always hand cairn this address
        netboot.address = "192.168.1.211";
        # the only usb serial adapter plugged in, to the 9 pin port on the
        # back of monument
        consoles.monument.device = "/dev/ttyUSB0";
      };
    };

    users.ryleu.parts = { };
  };
}
