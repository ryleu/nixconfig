# the server's side of kudzu: caddy answers <site>.<runner>.<domain> for every
# runner, with one wildcard certificate per runner. the runner passes tls through
# untouched, so the certificate lives here and not on the runner
#
# a plain nixos module with its own options. kudzu-upstream fills them in
{
  flake.modules.nixos.kudzu-serve =
    { config, lib, ... }:
    let
      cfg = config.services.kudzu.serve;

      site =
        runner: name: to:
        let
          host = "${name}.${runner}.${cfg.domain}";
        in
        ''
          @${name} host ${host}
          handle @${name} {
            ${lib.optionalString (to.redirectTo != null) "redir / ${to.redirectTo}"}
            reverse_proxy ${to.upstream}
          }
        '';

      runner = name: {
        name = "*.${name}.${cfg.domain}";
        # the default log file is named after the site, `*` and all
        value.logFormat = "output file ${config.services.caddy.logDir}/access-kudzu-${name}.log";
        value.extraConfig = ''
          tls {
            ${cfg.tls}
          }

          ${lib.concatStrings (lib.mapAttrsToList (site name) cfg.sites)}
          # <server>.<runner>.<domain> is the server's front page, or a line
          # saying which server the runner reached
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

      # the same things at <site>.<domain>, for networks that use a runner as
      # their dns server. one certificate per name, not a wildcard for the
      # whole domain
      short =
        name: body:
        lib.nameValuePair "${name}.${cfg.domain}" {
          logFormat = "output file ${config.services.caddy.logDir}/access-kudzu-short-${name}.log";
          extraConfig = ''
            tls {
              ${cfg.tls}
            }

            ${body}
          '';
        };

      shortSites =
        lib.mapAttrsToList (
          name: to:
          short name ''
            ${lib.optionalString (to.redirectTo != null) "redir / ${to.redirectTo}"}
            reverse_proxy ${to.upstream}
          ''
        ) cfg.sites
        ++ [
          (short cfg.name (
            if cfg.root != null then "reverse_proxy ${cfg.root}" else ''respond "kudzu: ${cfg.name}"''
          ))
          # the kudzu.local page loads this to see whether the device it is
          # shown on uses a runner for dns
          (short cfg.checkName ''
            header Access-Control-Allow-Origin *
            header Cache-Control no-store
            respond "kudzu-dns-ok"
          '')
        ];
    in
    {
      options.services.kudzu.serve = {
        enable = lib.mkEnableOption "serving this machine's sites to kudzu runners";
        name = lib.mkOption {
          type = lib.types.str;
          default = config.networking.hostName;
          description = "This server's name. <name>.<runner>.<domain> answers for the server itself.";
        };
        root = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "localhost:8082";
          description = "What to serve at <name>.<runner>.<domain>. A status line when unset.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          description = "Domain the runner hostnames are under.";
        };
        runners = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          description = "Names of the runners to answer for.";
        };
        sites = lib.mkOption {
          default = { };
          description = "What to serve at <site>.<runner>.<domain>.";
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
        shortNames = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Also answer <site>.<domain>, with no runner in the name.";
        };
        checkName = lib.mkOption {
          type = lib.types.str;
          default = "kudzu-check";
          description = "<checkName>.<domain> answers a fixed line, for telling whether a device uses a runner for dns.";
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
            assertion = !(cfg.sites ? ${cfg.name}) && !(cfg.sites ? ${cfg.checkName});
            message = "kudzu: the site '${cfg.name}' has the same name as the server, which is taken by the server itself";
          }
        ];

        services.caddy = {
          enable = true;
          virtualHosts = lib.listToAttrs (map runner cfg.runners ++ lib.optionals cfg.shortNames shortSites);
        };
      };
    };
}
