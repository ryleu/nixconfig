# fills in a runner's router, reporter, kudzu.local page and dns server from
# the rest of the flake: the sites that trellises expose are what this runner
# routes
{ config, lib, ... }:
let
  inherit (config.kudzu) domain checkName dashboardName;
  inherit (config.helpers) kudzuTrellises kudzuSites kudzuUnsharedSites;

  to = site: "${site.address}:443";
  everyTrellis = lib.mapAttrsToList (_: trellis: "${trellis.address}:443") kudzuTrellises;

  # the sites a runner may reach, each with the trellises that expose it
  exposed = lib.filterAttrs (_: at: at != [ ]) (
    lib.mapAttrs (_: lib.filter (site: site.exposed)) kudzuSites
  );
in
{
  requires.kudzu-runner = [
    "kudzu-router"
    "kudzu-reporter"
    "kudzu-portal"
    "kudzu-mdns"
    "kudzu-dns"
  ];

  flake.modules.nixos.kudzu-runner =
    { config, ... }:
    let
      runner = config.networking.hostName;
      inherit (config.services.kudzu) portal;
      enable = kudzuTrellises != { };
    in
    {
      assertions = map (message: {
        assertion = false;
        inherit message;
      }) kudzuUnsharedSites;

      services.kudzu = {
        router = {
          inherit enable;
          routes =
            # with the runner in the name, for a network that only has it
            # plugged in
            lib.mapAttrs' (name: at: lib.nameValuePair "${name}.${runner}.${domain}" (map to at)) exposed
            # without, for a network that uses it for dns
            // lib.mapAttrs' (name: at: lib.nameValuePair "${name}.${domain}" (map to at)) exposed
            # every trellis has the dashboard and the check name
            // lib.optionalAttrs enable {
              "${dashboardName}.${domain}" = everyTrellis;
              "${checkName}.${domain}" = everyTrellis;
            }
            // {
              # the one name the runner answers itself
              "${portal.name}.local" = [ "127.0.0.1:${toString portal.httpsPort}" ];
            };
        };
        reporter = {
          inherit enable domain;
          updaters = lib.mapAttrsToList (
            _: trellis: "http://${trellis.address}:${toString trellis.updaterPort}"
          ) kudzuTrellises;
        };
        portal = {
          inherit enable domain;
          dnsCheckUrl = "https://${checkName}.${domain}/";
          dashboardUrl = "https://${dashboardName}.${domain}/";
          sites = lib.mapAttrsToList (name: at: {
            inherit name;
            inherit (lib.head at) description;
            url = "https://${name}.${runner}.${domain}/";
            shortUrl = "https://${name}.${domain}/";
          }) exposed;
        };
        dns = {
          inherit enable;
          names = map (name: "${name}.${domain}") (
            lib.attrNames exposed
            ++ [
              dashboardName
              checkName
            ]
          );
        };
      };
    };
}
