# a small machine that sits beside others and looks after them when they
# cannot look after themselves: it holds their serial consoles, and serves
# the installer to the ones that boot from the network. any machine with a
# usb port and a network port will do
#
#   parts.lights-out = {
#     netboot.address = "192.168.1.5";
#     consoles.<machine>.device = "/dev/ttyUSB0";
#   };
#
# it is only ever reached over ssh
{
  requires.lights-out = [ "sshd" ];
}
