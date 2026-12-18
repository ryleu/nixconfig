# what every kudzu file has to agree on, kept in one place
{ config, lib, ... }:
let
  runners = lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts;
  trellises = lib.mapAttrs (_: host: host.parts.kudzu-trellis) (
    lib.filterAttrs (_: host: host.parts.kudzu-trellis != null) config.hosts
  );

  # sites that more than one trellis exposes without every one of them
  # marking the site as shared. two services that only happen to have the same
  # name would otherwise be treated as one, with connections spread over both
  unshared = lib.filterAttrs (_: at: lib.length at > 1 && lib.any (t: !t.shared) at) (
    lib.groupBy (t: t.site) (
      lib.concatLists (
        lib.mapAttrsToList (
          name: trellis:
          map (site: {
            inherit site;
            trellis = name;
            shared = lib.elem site trellis.shared;
          }) trellis.expose
        ) trellises
      )
    )
  );
in
{
  options.kudzu = {
    domain = lib.mkOption {
      type = lib.types.str;
      default = "holymike.com";
      description = ''
        Domain every kudzu name is under: <site>.<runner>.<domain>, and
        <site>.<domain> on a network that uses a runner for dns.
      '';
    };
    checkName = lib.mkOption {
      type = lib.types.str;
      default = "kudzu-check";
      description = ''
        <checkName>.<domain> answers a fixed line on every trellis. The
        kudzu.local page loads it to tell whether a device uses a runner for
        dns.
      '';
    };
  };

  config.helpers = {
    # name -> host record, for every runner
    kudzuRunners = runners;
    # name -> its kudzu-trellis settings, for every trellis
    kudzuTrellises = trellises;

    # runners and trellises both refuse to build while this has anything in it
    kudzuUnsharedSites = lib.mapAttrsToList (
      site: at:
      "kudzu: ${
        lib.concatMapStringsSep " and " (t: t.trellis) at
      } each expose a site called '${site}'. if it is one service on several trellises, list it under `shared` on all of them (missing on ${
        lib.concatMapStringsSep ", " (t: t.trellis) (lib.filter (t: !t.shared) at)
      }). if not, rename one"
    ) unshared;

    # prints "<address> <interface> <gateway>" for the route out to the lan,
    # or nothing when there is none. the lan address is the one the default
    # route leaves from, and the tailnet does not count
    kudzuLanAddress =
      pkgs:
      pkgs.writeShellApplication {
        name = "kudzu-lan-address";
        runtimeInputs = [
          pkgs.iproute2
          pkgs.jq
        ];
        text = ''
          ip -4 -j route get 1.1.1.1 2>/dev/null \
            | jq -r '.[0] | select(.dev != "tailscale0" and .prefsrc != null) | "\(.prefsrc) \(.dev) \(.gateway // "")"' \
            || true
        '';
      };
  };
}
