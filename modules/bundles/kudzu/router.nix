# the runner's hostname router. reads the name a tls client asks for and pipes
# the connection, still encrypted, to wherever that name is served. the runner
# holds no certificates
#
# a plain nixos module with its own options. the kudzu bundle fills them in
{
  flake.modules.nixos.kudzu-router =
    { config, lib, ... }:
    let
      cfg = config.services.kudzu.router;
    in
    {
      options.services.kudzu.router = {
        enable = lib.mkEnableOption "the kudzu hostname router";
        routes = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = { };
          example = {
            "amp.cairn.holymike.com" = "100.86.13.121:443";
          };
          description = "Where to send a tls connection, by the hostname it asks for.";
        };
      };

      config = lib.mkIf cfg.enable {
        services.nginx = {
          enable = true;

          streamConfig = ''
            map $ssl_preread_server_name $kudzu_upstream {
              ${lib.concatStringsSep "\n  " (lib.mapAttrsToList (name: to: "${name} ${to};") cfg.routes)}
              # nothing listens here, so an unknown name is dropped
              default 127.0.0.1:9;
            }

            server {
              listen 443;
              listen [::]:443;
              ssl_preread on;
              proxy_pass $kudzu_upstream;
              proxy_connect_timeout 5s;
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
