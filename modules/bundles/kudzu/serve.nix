# the server's side of kudzu: caddy answers <site>.<box>.<domain> for every
# box, with one wildcard certificate per box. the box passes tls through
# untouched, so the certificate lives here and not on the box
#
# a plain nixos module with its own options. kudzu-upstream fills them in
{
  flake.modules.nixos.kudzu-serve =
    { config, lib, ... }:
    let
      cfg = config.services.kudzu.serve;

      site =
        box: name: to:
        let
          host = "${name}.${box}.${cfg.domain}";
        in
        ''
          @${name} host ${host}
          handle @${name} {
            ${lib.optionalString (to.redirectTo != null) "redir / ${to.redirectTo}"}
            reverse_proxy ${to.upstream}
          }
        '';

      box = name: {
        name = "*.${name}.${cfg.domain}";
        # the default log file is named after the site, `*` and all
        value.logFormat = "output file ${config.services.caddy.logDir}/access-kudzu-${name}.log";
        value.extraConfig = ''
          tls {
            ${cfg.tls}
          }

          ${lib.concatStrings (lib.mapAttrsToList (site name) cfg.sites)}
          # <server>.<box>.<domain> is the server's front page, or a line
          # saying which server the box reached
          @self host ${cfg.name}.${name}.${cfg.domain}
          handle @self {
            ${
              if cfg.root != null then
                "reverse_proxy ${cfg.root}"
              else
                ''respond "kudzu: ${cfg.name} via ${name}"''
            }
          }

          handle {
            abort
          }
        '';
      };
    in
    {
      options.services.kudzu.serve = {
        enable = lib.mkEnableOption "serving this machine's sites to kudzu boxes";
        name = lib.mkOption {
          type = lib.types.str;
          default = config.networking.hostName;
          description = "This server's name. <name>.<box>.<domain> answers for the server itself.";
        };
        root = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "localhost:8082";
          description = "What to serve at <name>.<box>.<domain>. A status line when unset.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          description = "Domain the box hostnames are under.";
        };
        boxes = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          description = "Names of the boxes to answer for.";
        };
        sites = lib.mkOption {
          default = { };
          description = "What to serve at <site>.<box>.<domain>.";
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                upstream = lib.mkOption {
                  type = lib.types.str;
                  description = "Where the service listens.";
                };
                redirectTo = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                  description = "Send / here, for a service that only works under a path.";
                };
              };
            }
          );
        };
        tls = lib.mkOption {
          type = lib.types.lines;
          default = ''
            dns cloudflare {env.CLOUDFLARE_API_TOKEN}
            resolvers 1.1.1.1
          '';
          description = ''
            How caddy gets each wildcard certificate. The default needs a caddy
            built with the cloudflare dns plugin and CLOUDFLARE_API_TOKEN in
            its environment.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = !(cfg.sites ? ${cfg.name});
            message = "kudzu: the site '${cfg.name}' has the same name as the server, which is taken by the server itself";
          }
        ];

        services.caddy = {
          enable = true;
          virtualHosts = lib.listToAttrs (map box cfg.boxes);
        };
      };
    };
}
