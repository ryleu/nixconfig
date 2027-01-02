# a machine that boots through uefi from a drive of its own: a pc, a laptop
# or a rack server, and not a board that boots from an sd card
#
# requiring the disk part here makes its settings mandatory: leave one unset
# and the build says so
{
  requires.uefi = [ "disk" ];
}
