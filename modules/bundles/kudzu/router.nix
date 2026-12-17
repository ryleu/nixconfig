# the runner's hostname router. reads the name a tls client asks for and pipes
# the connection, still encrypted, to a trellis that serves that name. the
# runner holds no certificates for them
#
# a name can have more than one trellis behind it. each connection picks one
# at random, and moves to another when the one it picked does not answer
#
# a plain nixos module with its own options. the kudzu bundle fills them in
{
  flake.modules.nixos.kudzu-router =
    { config, lib, ... }:
    let
      cfg = config.services.kudzu.router;

      # one nginx group for each distinct set of places a name can go
      groupName =
        targets:
        "kudzu_"
        + lib.substring 0 12 (builtins.hashString "sha256" (toString (lib.sort lib.lessThan targets)));
      groups = lib.unique (map (lib.sort lib.lessThan) (lib.attrValues cfg.routes));

      group = targets: ''
        upstream ${groupName targets} {
          random;
          ${lib.concatMapStringsSep "\n  " (to: "server ${to} max_fails=1 fail_timeout=30s;") targets}
        }
      '';
    in
    {
      options.services.kudzu.router = {
        enable = lib.mkEnableOption "the kudzu hostname router";
        routes = lib.mkOption {
          type = lib.types.attrsOf (lib.types.nonEmptyListOf lib.types.str);
          default = { };
          example = {
            "amp.runner-01.holymike.com" = [
              "100.86.13.121:443"
              "100.90.1.2:443"
            ];
          };
          description = ''
            Where to send a tls connection, by the hostname it asks for. With
            more than one place, each connection picks one at random and
            falls back to the others.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        services.nginx = {
          enable = true;

          streamConfig = ''
            ${lib.concatMapStrings group groups}
            # nothing listens here, so an unknown name is dropped
            upstream kudzu_nowhere {
              server 127.0.0.1:9;
            }

            map $ssl_preread_server_name $kudzu_upstream {
              ${lib.concatStringsSep "\n  " (
                lib.mapAttrsToList (name: targets: "${name} ${groupName targets};") cfg.routes
              )}
              default kudzu_nowhere;
            }

            server {
              listen 443;
              listen [::]:443;
              ssl_preread on;
              proxy_pass $kudzu_upstream;
              # how long to wait on one trellis before trying the next
              proxy_connect_timeout 3s;
            }
          '';

          # plain http only ever redirects
          virtualHosts.kudzu-redirect = {
            default = true;
            locations."/".return = "301 https://$host$request_uri";
          };
        };

        networking.firewall.allowedTCPPorts = [
          80
          443
        ];
      };
    };
}
