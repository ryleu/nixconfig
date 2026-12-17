# fills in the box's router and reporter from the rest of the flake: every
# host that plugs in kudzu-upstream is somewhere this box routes to
{ config, lib, ... }:
let
  servers = lib.mapAttrs (_: host: host.parts.kudzu-upstream) (
    lib.filterAttrs (_: host: host.parts.kudzu-upstream != null) config.hosts
  );
in
{
  requires.kudzu = [
    "kudzu-router"
    "kudzu-reporter"
  ];

  settings.kudzu =
    { lib, ... }:
    {
      options.domain = lib.mkOption {
        type = lib.types.str;
        default = "holymike.com";
        description = "Domain the box's hostnames are under: <site>.<box>.<domain>.";
      };
    };

  flake.modules.nixos.kudzu =
    { config, ... }:
    let
      box = config.networking.hostName;
      inherit (config.parts.kudzu) domain;

      # a server answers for its own name and for each site it exposes
      names = lib.concatLists (
        lib.mapAttrsToList (
          name: server:
          map (site: {
            inherit site;
            to = "${server.address}:443";
          }) ([ name ] ++ server.expose)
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
          routes = lib.listToAttrs (map (n: lib.nameValuePair "${n.site}.${box}.${domain}" n.to) names);
        };
        reporter = {
          enable = servers != { };
          inherit domain;
          updaters = lib.mapAttrsToList (
            _: server: "http://${server.address}:${toString server.updaterPort}"
          ) servers;
        };
      };
    };
}
