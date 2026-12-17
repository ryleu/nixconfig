# fills in a runner's router, reporter, kudzu.local page and dns server from
# the rest of the flake: every host that plugs in kudzu-trellis is somewhere
# this runner routes to
flake@{ config, lib, ... }:
let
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

  # a trellis's caddy sites as it ends up configured, for their descriptions
  sitesOf = name: config.flake.nixosConfigurations.${name}.config.parts.caddy.sites;
in
{
  # runners and trellises both refuse to build while this has anything in it
  helpers.kudzuUnsharedSites = lib.mapAttrsToList (
    site: at:
    "kudzu: ${
      lib.concatMapStringsSep " and " (t: t.trellis) at
    } each expose a site called '${site}'. if it is one service on several trellises, list it under `shared` on all of them (missing on ${
      lib.concatMapStringsSep ", " (t: t.trellis) (lib.filter (t: !t.shared) at)
    }). if not, rename one"
  ) unshared;

  requires.kudzu = [
    "kudzu-router"
    "kudzu-reporter"
    "kudzu-portal"
    "kudzu-dns"
  ];

  settings.kudzu =
    { lib, ... }:
    {
      options.domain = lib.mkOption {
        type = lib.types.str;
        default = "holymike.com";
        description = "Domain the runner's hostnames are under: <site>.<runner>.<domain>.";
      };
    };

  flake.modules.nixos.kudzu =
    { config, ... }:
    let
      inherit (flake.config.helpers) kudzuUnsharedSites;
      runner = config.networking.hostName;
      inherit (config.parts.kudzu) domain;
      inherit (config.services.kudzu) portal;

      # a trellis answers for its own name and for each site it exposes
      served = lib.concatLists (
        lib.mapAttrsToList (
          name: trellis:
          map (site: {
            inherit site;
            trellis = name;
            to = "${trellis.address}:443";
            short = trellis.shortNames;
          }) ([ name ] ++ trellis.expose)
        ) trellises
      );

      # site -> every trellis that serves it. a site that several trellises
      # expose can be reached through any of them
      everywhere = lib.groupBy (s: s.site) served;
      # the same, counting only trellises that also serve the short names
      short = lib.filterAttrs (_: at: at != [ ]) (lib.mapAttrs (_: lib.filter (s: s.short)) everywhere);
      targets = map (s: s.to);

      checkName = "kudzu-check";
      url = site: "https://${site}.${runner}.${domain}/";
      shortUrl = site: if short ? ${site} then "https://${site}.${domain}/" else null;

      # what the kudzu.local page lists: each trellis's front page if it
      # shares one, then the sites
      listed =
        lib.mapAttrsToList (name: _: {
          inherit name;
          url = url name;
          shortUrl = shortUrl name;
          description = "Front page";
        }) (lib.filterAttrs (_: trellis: trellis.exposeRoot) trellises)
        ++ lib.mapAttrsToList (site: at: {
          name = site;
          url = url site;
          shortUrl = shortUrl site;
          inherit ((sitesOf (lib.head at).trellis).${site}) description;
        }) (lib.filterAttrs (site: _: !(trellises ? ${site})) everywhere);
    in
    {
      assertions =
        map (message: {
          assertion = false;
          inherit message;
        }) kudzuUnsharedSites
        ++ [
          {
            # its own name is the one thing only that trellis answers for
            assertion = lib.all (name: lib.length everywhere.${name} == 1) (lib.attrNames trellises);
            message = "kudzu: a trellis exposes a site that has the same name as a trellis (${lib.concatStringsSep ", " (lib.attrNames trellises)})";
          }
        ];

      services.kudzu = {
        router = {
          enable = trellises != { };
          routes =
            lib.mapAttrs' (site: at: lib.nameValuePair "${site}.${runner}.${domain}" (targets at)) everywhere
            // lib.mapAttrs' (site: at: lib.nameValuePair "${site}.${domain}" (targets at)) short
            # every trellis that serves short names answers the check name
            // lib.optionalAttrs (short != { }) {
              "${checkName}.${domain}" = lib.unique (targets (lib.concatLists (lib.attrValues short)));
            }
            // {
              # the one name the runner answers itself
              "${portal.name}.local" = [ "127.0.0.1:${toString portal.httpsPort}" ];
            };
        };
        reporter = {
          enable = trellises != { };
          inherit domain;
          updaters = lib.mapAttrsToList (
            _: trellis: "http://${trellis.address}:${toString trellis.updaterPort}"
          ) trellises;
        };
        portal = {
          enable = trellises != { };
          inherit domain;
          sites = listed;
          dnsCheckUrl = if short != { } then "https://${checkName}.${domain}/" else null;
        };
        dns = {
          enable = short != { };
          names = map (site: "${site}.${domain}") (lib.attrNames short) ++ [ "${checkName}.${domain}" ];
        };
      };
    };
}
