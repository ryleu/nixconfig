# the index at https://<host>.<tailnet>/. lists everything registered with
# caddy, plus whatever is added here:
#
#   parts.homepage.services.<name> = { href = "https://..."; };
{
  requires.homepage = [ "caddy" ];

  settings.homepage =
    { lib, ... }:
    {
      options = {
        port = lib.mkOption {
          type = lib.types.port;
          default = 8082;
          description = "Local port homepage listens on.";
        };
        services = lib.mkOption {
          default = { };
          description = "Extra entries, for things caddy does not serve.";
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                href = lib.mkOption {
                  type = lib.types.str;
                  description = "Where the entry links to.";
                };
                description = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                  description = "One line about the service.";
                };
                icon = lib.mkOption {
                  type = lib.types.str;
                  default = "mdi-web";
                  description = "Icon name, as homepage takes them.";
                };
                group = lib.mkOption {
                  type = lib.types.str;
                  default = "Elsewhere";
                  description = "Heading the entry goes under.";
                };
              };
            }
          );
        };
      };
    };

  flake.modules.nixos.homepage =
    { config, lib, ... }:
    let
      homepage = config.parts.homepage;
      caddy = config.parts.caddy;
      domain = "${config.networking.hostName}.${caddy.tailnet}";

      # what caddy serves, as entries
      served = lib.mapAttrs (name: site: {
        href =
          if site.port != null then
            "https://${domain}:${toString site.port}/"
          else
            "https://${domain}/_/${name}/";
        inherit (site) description icon;
        group = "Services";
      }) caddy.sites;

      entries = served // homepage.services;
      groups = lib.unique (lib.mapAttrsToList (_: entry: entry.group) entries);
    in
    {
      # make sure homepage is the root
      parts.caddy.root = lib.mkForce "localhost:${toString homepage.port}";

      services.homepage-dashboard = {
        enable = true;
        listenPort = homepage.port;
        allowedHosts = domain;

        settings.title = config.networking.hostName;

        services = map (group: {
          ${group} = lib.mapAttrsToList (name: entry: {
            ${name} = {
              inherit (entry) href description icon;
            };
          }) (lib.filterAttrs (_: entry: entry.group == group) entries);
        }) groups;
      };
    };
}
