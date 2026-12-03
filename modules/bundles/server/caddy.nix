# caddy for HTTPS from tailscale
#
# usage:
#
#   requires.<part> = [ "caddy" ];
#   parts.caddy.sites.<name> = { upstream = "localhost:1234"; };
{
  settings.caddy =
    { lib, ... }:
    {
      options = {
        tailnet = lib.mkOption {
          type = lib.types.str;
          default = "fawn-stonecat.ts.net";
          description = "MagicDNS suffix of the tailnet.";
        };
        root = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Where to send everything that is not under /_/.";
        };
        sites = lib.mkOption {
          default = { };
          description = "Services to serve over https, by name.";
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                upstream = lib.mkOption {
                  type = lib.types.str;
                  example = "localhost:8080";
                  description = "Where the service listens.";
                };
                port = lib.mkOption {
                  type = lib.types.nullOr lib.types.port;
                  default = null;
                  description = ''
                    Serve under a dedicated port at the top level.
                    Useful for services that do not support alternative paths.
                  '';
                };
                stripPrefix = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                  description = ''
                    Remove /_/<name> before passing the request on.
                  '';
                };
                description = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                  description = "One line about the service, for the homepage.";
                };
                icon = lib.mkOption {
                  type = lib.types.str;
                  default = "mdi-web";
                  description = "Icon for the homepage.";
                };
              };
            }
          );
        };
      };
    };

  flake.modules.nixos.caddy =
    { config, lib, ... }:
    let
      caddy = config.parts.caddy;
      domain = "${config.networking.hostName}.${caddy.tailnet}";

      onPath = lib.filterAttrs (_: site: site.port == null) caddy.sites;
      onPort = lib.filterAttrs (_: site: site.port != null) caddy.sites;
      ports = lib.mapAttrsToList (_: site: site.port) onPort;

      # all plain `handle` blocks, so caddy sorts them longest path first and
      # the catch-all for the root goes last
      pathSite = name: site: ''
        redir /_/${name} /_/${name}/
        handle /_/${name}/* {
          ${lib.optionalString site.stripPrefix "uri strip_prefix /_/${name}"}
          reverse_proxy ${site.upstream}
        }
      '';
    in
    {
      assertions = [
        {
          assertion = lib.allUnique ([ 443 ] ++ ports);
          message = "caddy: multiple services attempting to bind to one port (${
            lib.concatStringsSep ", " (lib.mapAttrsToList (name: site: "${name}=${toString site.port}") onPort)
          })";
        }
      ];

      services.caddy = {
        enable = true;
        virtualHosts = {
          ${domain}.extraConfig =
            lib.concatStrings (lib.mapAttrsToList pathSite onPath)
            + lib.optionalString (caddy.root != null) ''
              handle {
                reverse_proxy ${caddy.root}
              }
            '';
        }
        // lib.mapAttrs' (
          _: site:
          lib.nameValuePair "${domain}:${toString site.port}" {
            extraConfig = "reverse_proxy ${site.upstream}";
          }
        ) onPort;
      };

      # tell tailscale that caddy is allowed the SSL certs
      services.tailscale.permitCertUid = config.services.caddy.user;

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
        80
        443
      ]
      ++ ports;
    };
}
