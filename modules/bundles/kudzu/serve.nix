# the trellis's side of kudzu: caddy answers for every site registered on this
# machine. runners pass tls through untouched, so the certificates live here
# and not on the runners
#
#   <site>.<domain>            every site, one certificate each
#   <site>.<runner>.<domain>   sites that are exposed, one wildcard
#                              certificate per runner
#   <checkName>.<domain>       a fixed line
#
# a plain nixos module with its own options. kudzu-trellis fills them in
{
  flake.modules.nixos.kudzu-serve =
    { config, lib, ... }:
    let
      cfg = config.services.kudzu.serve;
      exposed = lib.filterAttrs (_: site: site.exposed) cfg.sites;

      tls = ''
        tls {
          ${cfg.tls}
        }
      '';

      short = name: body: {
        name = "${name}.${cfg.domain}";
        value = {
          logFormat = "output file ${config.services.caddy.logDir}/access-kudzu-${name}.log";
          extraConfig = tls + body;
        };
      };

      runner = name: {
        name = "*.${name}.${cfg.domain}";
        value = {
          # the default log file is named after the site, `*` and all
          logFormat = "output file ${config.services.caddy.logDir}/access-kudzu-runner-${name}.log";
          extraConfig =
            tls
            + lib.concatStrings (
              lib.mapAttrsToList (site: to: ''
                @${site} host ${site}.${name}.${cfg.domain}
                handle @${site} {
                  reverse_proxy ${to.upstream}
                }
              '') exposed
            )
            + ''
              handle {
                abort
              }
            '';
        };
      };
    in
    {
      options.services.kudzu.serve = {
        enable = lib.mkEnableOption "serving this machine's sites under kudzu names";
        domain = lib.mkOption {
          type = lib.types.str;
          description = "Domain the names are under.";
        };
        runners = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          description = "Names of the runners to answer exposed sites for.";
        };
        sites = lib.mkOption {
          default = { };
          description = "What to serve at <site>.<domain>.";
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                upstream = lib.mkOption {
                  type = lib.types.str;
                  description = "Where the service listens.";
                };
                exposed = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                  description = "Also answer at <site>.<runner>.<domain>, for a network with a runner.";
                };
              };
            }
          );
        };
        checkName = lib.mkOption {
          type = lib.types.str;
          description = "<checkName>.<domain> answers a fixed line, for telling whether a device uses a runner for dns.";
        };
        tls = lib.mkOption {
          type = lib.types.lines;
          default = ''
            dns cloudflare {env.CLOUDFLARE_API_TOKEN}
            resolvers 1.1.1.1
          '';
          description = ''
            How caddy gets each certificate. The default needs a caddy built
            with the cloudflare dns plugin and CLOUDFLARE_API_TOKEN in its
            environment.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = !(cfg.sites ? ${cfg.checkName});
            message = "kudzu: a site cannot be called '${cfg.checkName}', which is the name runners are checked with";
          }
        ];

        services.caddy = {
          enable = true;
          virtualHosts = lib.listToAttrs (
            lib.mapAttrsToList (name: to: short name "reverse_proxy ${to.upstream}") cfg.sites
            ++ [
              # the kudzu.local page loads this to see whether the device it
              # is shown on uses a runner for dns
              (short cfg.checkName ''
                header Access-Control-Allow-Origin *
                header Cache-Control no-store
                respond "kudzu-dns-ok"
              '')
            ]
            ++ lib.optionals (exposed != { }) (map runner cfg.runners)
          );
        };
      };
    };
}
