# a vine: fills in its router, reporter, kudzu.local page, dns server and
# first-boot join from the fleet it is in. the sites that crowns expose
# are what a vine routes
#
#   services.kudzu.fleet = <the fleet>;
#   services.kudzu.vine.enable = true;
#
# says nothing about the rest of the machine. ./appliance.nix does
{ config, lib, ... }:
let
  cfg = config.services.kudzu.vine;
  inherit (config.services.kudzu) fleet portal;
  inherit (fleet) domain checkName dashboardName;
  inherit (import ../fleet/lib.nix { inherit lib; } fleet) exposed assertions;

  to = site: "${site.address}:443";
  everyCrown = lib.mapAttrsToList (_: crown: "${crown.address}:443") fleet.crowns;

  # with no crown there is nothing to route to
  enable = fleet.crowns != { };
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

  options.services.kudzu.vine = {
    enable = lib.mkEnableOption "being a vine in the fleet";
    name = lib.mkOption {
      type = lib.types.str;
      default = config.networking.hostName;
      defaultText = lib.literalExpression "config.networking.hostName";
      description = "This vine's name in the fleet, and on the tailnet.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = assertions ++ [
      {
        assertion = fleet.vines ? ${cfg.name};
        message = "kudzu: the fleet has no vine called '${cfg.name}', so no crown would answer for it";
      }
    ];

    services.kudzu = {
      # with the key kudzu-provision left on the card
      join.enable = true;
      router = {
        inherit enable;
        routes =
          # with the vine in the name, for a network that only has it
          # plugged in
          lib.mapAttrs' (name: at: lib.nameValuePair "${name}.${cfg.name}.${domain}" (map to at)) exposed
          # without, for a network that uses it for dns
          // lib.mapAttrs' (name: at: lib.nameValuePair "${name}.${domain}" (map to at)) exposed
          # every crown has the dashboard and the check name
          // lib.optionalAttrs enable {
            "${dashboardName}.${domain}" = everyCrown;
            "${checkName}.${domain}" = everyCrown;
          }
          // {
            # the one name the vine answers itself
            "${portal.name}.local" = [ "127.0.0.1:${toString portal.httpsPort}" ];
          };
      };
      reporter = {
        inherit enable domain;
        vine = cfg.name;
        updaters = lib.mapAttrsToList (
          _: crown: "http://${crown.address}:${toString crown.updaterPort}"
        ) fleet.crowns;
      };
      portal = {
        inherit enable domain;
        vine = cfg.name;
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
