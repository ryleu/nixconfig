# fills in the runner's router, reporter and kudzu.local page from the rest of
# the flake: every host that plugs in kudzu-upstream is somewhere this runner
# routes to
{ config, lib, ... }:
let
  servers = lib.mapAttrs (_: host: host.parts.kudzu-upstream) (
    lib.filterAttrs (_: host: host.parts.kudzu-upstream != null) config.hosts
  );

  # a server's caddy sites as it ends up configured, for their descriptions
  sitesOf = name: config.flake.nixosConfigurations.${name}.config.parts.caddy.sites;
in
{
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
      runner = config.networking.hostName;
      inherit (config.parts.kudzu) domain;

      # a server answers for its own name and for each site it exposes
      names = lib.concatLists (
        lib.mapAttrsToList (
          name: server:
          map (site: {
            inherit site;
            to = "${server.address}:443";
            short = server.shortNames;
          }) ([ name ] ++ server.expose)
        ) servers
      );

      url = site: "https://${site}.${runner}.${domain}/";
      shortUrl = site: "https://${site}.${domain}/";

      # the same names with no runner in them, for a lan that uses this runner as
      # its dns server. only from servers that serve them
      shortNames = lib.filter (n: n.short) names;
      checkName = "kudzu-check";

      # what the kudzu.local page lists: each server's front page if it
      # shares one, then its sites
      listed = lib.concatLists (
        lib.mapAttrsToList (
          name: server:
          lib.optional server.exposeRoot {
            inherit name;
            url = url name;
            shortUrl = if server.shortNames then shortUrl name else null;
            description = "Front page";
          }
          ++ map (site: {
            name = site;
            url = url site;
            shortUrl = if server.shortNames then shortUrl site else null;
            inherit ((sitesOf name).${site}) description;
          }) server.expose
        ) servers
      );
    in
    {
      assertions = [
        {
          assertion = lib.allUnique (map (n: n.site) names);
          message = "kudzu: two servers serve a site with the same name (${
            lib.concatMapStringsSep ", " (n: n.site) names
          })";
        }
      ];

      services.kudzu = {
        router = {
          enable = servers != { };
          routes =
            lib.listToAttrs (map (n: lib.nameValuePair "${n.site}.${runner}.${domain}" n.to) names)
            // lib.listToAttrs (map (n: lib.nameValuePair "${n.site}.${domain}" n.to) shortNames)
            # every server answers the check name. the first one will do
            // lib.optionalAttrs (shortNames != [ ]) {
              "${checkName}.${domain}" = (lib.head shortNames).to;
            }
            // {
              # the one name the runner answers itself
              "${config.services.kudzu.portal.name}.local" =
                "127.0.0.1:${toString config.services.kudzu.portal.httpsPort}";
            };
        };
        reporter = {
          enable = servers != { };
          inherit domain;
          updaters = lib.mapAttrsToList (
            _: server: "http://${server.address}:${toString server.updaterPort}"
          ) servers;
        };
        portal = {
          enable = servers != { };
          inherit domain;
          sites = listed;
          dnsCheckUrl = if shortNames != [ ] then "https://${checkName}.${domain}/" else null;
        };
        dns = {
          enable = shortNames != [ ];
          names = map (n: "${n.site}.${domain}") shortNames ++ [ "${checkName}.${domain}" ];
        };
      };
    };
}
