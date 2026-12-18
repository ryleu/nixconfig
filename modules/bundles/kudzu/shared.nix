# what every kudzu file has to agree on, kept in one place
{ config, lib, ... }:
let
  runners = lib.filterAttrs (_: host: host.parts.kudzu-runner != null) config.hosts;
  trellises = lib.mapAttrs (_: host: host.parts.kudzu-trellis) (
    lib.filterAttrs (_: host: host.parts.kudzu-trellis != null) config.hosts
  );

  # what is registered on a trellis, as that machine ends up configured:
  # name -> { upstream, description, icon }
  sitesOn = trellis: config.flake.nixosConfigurations.${trellis}.config.parts.kudzu.sites;

  # every site, each with the trellises it is registered on:
  # name -> [ { trellis, address, shared, exposed, description, icon } ]
  sites = lib.groupBy (site: site.name) (
    lib.concatLists (
      lib.mapAttrsToList (
        trellis: settings:
        lib.mapAttrsToList (name: site: {
          inherit name trellis;
          inherit (settings) address;
          inherit (site) description icon;
          shared = lib.elem name settings.shared;
          exposed = lib.elem name settings.expose;
        }) (sitesOn trellis)
      ) trellises
    )
  );

  # sites on more than one trellis without every one of them marking the site
  # as shared. two services that only happen to have the same name would
  # otherwise be treated as one, with connections spread over both
  unshared = lib.filterAttrs (_: at: lib.length at > 1 && lib.any (site: !site.shared) at) sites;
in
{
  options.kudzu = {
    domain = lib.mkOption {
      type = lib.types.str;
      default = "holymike.com";
      description = ''
        Domain every kudzu name is under: <site>.<domain>, and
        <site>.<runner>.<domain> on a network that has a runner but does not
        use it for dns.
      '';
    };
    tailnet = lib.mkOption {
      type = lib.types.str;
      default = "fawn-stonecat.ts.net";
      description = "MagicDNS suffix of the tailnet the runners and trellises are on.";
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
    dashboardName = lib.mkOption {
      type = lib.types.str;
      default = "kudzu";
      description = "<dashboardName>.<domain> is the dashboard that lists every site. Every trellis serves it.";
    };
  };

  config.helpers = {
    # name -> host record, for every runner
    kudzuRunners = runners;
    # name -> its kudzu-trellis settings, for every trellis
    kudzuTrellises = trellises;
    # name -> the trellises a site is registered on, for every site
    kudzuSites = sites;

    # runners and trellises both refuse to build while this has anything in it
    kudzuUnsharedSites = lib.mapAttrsToList (
      name: at:
      "kudzu: ${
        lib.concatMapStringsSep " and " (site: site.trellis) at
      } each have a site called '${name}'. if it is one service on several trellises, list it under `shared` on all of them (missing on ${
        lib.concatMapStringsSep ", " (site: site.trellis) (lib.filter (site: !site.shared) at)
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
