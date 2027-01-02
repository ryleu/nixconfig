# every machine has to say what manages its network and what it shows once it
# is up. requiring those parts here makes their settings mandatory: leave one
# unset and the build says so
#
# what it boots from is not here. a machine with uefi and a drive of its own
# plugs in `uefi`
{
  requires.base = [
    "network"
    "session"
  ];
}
