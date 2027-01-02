# only until monument has joined the tailnet. delete this file then
#
# a trellis has to be in the fleet with its tailnet address, and monument has
# none before its first `tailscale up`. this tells monument alone that it is
# in the fleet, so it builds and installs, and no runner or other trellis
# routes to an address that is not there
#
# once it is up:
#
#   1. add it to fleet/fleet.nix with the address from `tailscale ip -4`
#   2. add its age key to .sops.yaml, on secrets/obelisk.yaml, which has
#      kudzu-cloudflare-env, and `sops updatekeys` that file. caddy and
#      kudzu-updater do not start without that secret
#   3. delete this file, then deploy monument, obelisk and the runners
{
  hosts.monument.modules = [
    { services.kudzu.fleet.trellises.monument.address = "0.0.0.0"; }
  ];
}
