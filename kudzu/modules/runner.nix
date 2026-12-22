# a runner: fills in its router, reporter, kudzu.local page, dns server and
# first-boot join from the fleet it is in. the sites that trellises expose
# are what a runner routes
#
#   services.kudzu.fleet = <the fleet>;
#   services.kudzu.runner.enable = true;
#
# says nothing about the rest of the machine. ./appliance.nix does
{ config, lib, ... }:
let
  cfg = config.services.kudzu.runner;
  inherit (config.services.kudzu) fleet portal;
  inherit (fleet) domain checkName dashboardName;
  inherit (import ../fleet/lib.nix { inherit lib; } fleet) exposed assertions;

  to = site: "${site.address}:443";
  everyTrellis = lib.mapAttrsToList (_: trellis: "${trellis.address}:443") fleet.trellises;

  # with no trellis there is nothing to route to
  enable = fleet.trellises != { };
in
{
  imports = [
    ./fleet.nix
    ./router.nix
    ./reporter.nix
    ./portal.nix
    ./mdns.nix
    ./dns.nix
    ./join.nix
  ];

  options.services.kudzu.runner = {
    enable = lib.mkEnableOption "being a runner in the fleet";
    name = lib.mkOption {
      type = lib.types.str;
      default = config.networking.hostName;
      defaultText = lib.literalExpression "config.networking.hostName";
      description = "This runner's name in the fleet, and on the tailnet.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = assertions ++ [
      {
        assertion = fleet.runners ? ${cfg.name};
        message = "kudzu: the fleet has no runner called '${cfg.name}', so no trellis would answer for it";
      }
    ];

    services.kudzu = {
      # with the key kudzu-provision left on the card
      join.enable = true;
      router = {
        inherit enable;
        routes =
          # with the runner in the name, for a network that only has it
          # plugged in
          lib.mapAttrs' (name: at: lib.nameValuePair "${name}.${cfg.name}.${domain}" (map to at)) exposed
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
        runner = cfg.name;
        updaters = lib.mapAttrsToList (
          _: trellis: "http://${trellis.address}:${toString trellis.updaterPort}"
        ) fleet.trellises;
      };
      portal = {
        inherit enable domain;
        runner = cfg.name;
        dnsCheckUrl = "https://${checkName}.${domain}/";
        dashboardUrl = "https://${dashboardName}.${domain}/";
        sites = lib.mapAttrsToList (name: at: {
          inherit name;
          inherit (lib.head at) description;
          url = "https://${name}.${cfg.name}.${domain}/";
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
