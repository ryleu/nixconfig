# monument is reached through its serial port, with a pi on the other end
# standing in for a keyboard and a screen. everything that can be is on the
# serial line: the bios and the boot menu (redirected by the bios), the boot
# messages, the emergency shell and a login. the vga port shows the same
# thing, drawn by the cpu
#
# the bios has to agree (F2 -> System BIOS -> Serial Communication):
#
#   Serial Communication        On with Console Redirection via COM1
#   Serial Port Address         Serial Device1=COM1, Serial Device2=COM2
#   External Serial Connector   Serial Device 1
#   Failsafe Baud Rate          115200
#   Redirection After Boot      Disabled
#
# the last one stops the bios writing over linux once linux has the port
{
  hosts.monument.modules = [
    (
      { lib, ... }:
      let
        # COM1, the 9 pin port on the back
        port = "ttyS0";
        baud = 115200;
      in
      {
        boot = {
          # kernel messages go to both. the last one is also /dev/console:
          # where systemd writes, and where the emergency shell opens. naming
          # the serial port here is also what starts a login on it
          #
          # monument has no splash part, so nothing hides the messages
          kernelParams = [
            "console=tty0"
            "console=${port},${toString baud}n8"
          ];

          # uefi hides the menu until space is held, which a serial line
          # cannot do. this leaves time to pick an older generation
          loader.timeout = lib.mkForce 5;

          # a root shell when the initrd cannot mount the disk. root has no
          # password to ask for, and the disk is not encrypted, so anyone at
          # the console could read it anyway
          initrd.systemd.emergencyAccess = true;
        };
      }
    )
  ];
}
