# http://kudzu.local: the same name on every lan with a runner. lists what the
# runner serves and says whether its links work on this network. plain http
# and easy to spoof on a lan, so it is a signpost only: it never asks for a
# login
#
# browsers and phones that insist on https get the same page with a
# certificate the runner signs for itself. nobody can hold a trusted one for a
# .local name, so that is a warning to click through, which beats a dead
# connection. the key is worth nothing to a thief: no device trusts it
#
# the page itself is the kudzu-portal package
#
# a plain nixos module with its own options. kudzu-runner fills them in
{ inputs, ... }:
{
  flake.modules.nixos.kudzu-portal =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.kudzu.portal;
      packages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
      host = "${cfg.name}.local";
      stateDir = "/var/lib/kudzu-portal";

      # what differs from one runner to the next. the page reads it
      settings = pkgs.writeText "config.json" (
        builtins.toJSON {
          inherit (cfg) runner domain sites;
          checkUrl = cfg.dnsCheckUrl;
          inherit (cfg) dashboardUrl;
        }
      );
      file = path: {
        alias = path;
        extraConfig = ''
          default_type application/json;
          add_header Cache-Control no-store;
        '';
      };
    in
    {
      options.services.kudzu.portal = {
        enable = lib.mkEnableOption "the kudzu.local page";
        name = lib.mkOption {
          type = lib.types.str;
          default = "kudzu";
          description = ''
            The page is at http://<name>.local. Not the machine's own name, so
            that it is the same on every lan.
          '';
        };
        runner = lib.mkOption {
          type = lib.types.str;
          default = config.networking.hostName;
          description = "This runner's name, shown on the page.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          description = "Domain the runner's hostnames are under, named in the page's advice.";
        };
        sites = lib.mkOption {
          default = [ ];
          description = "What the page lists, in order.";
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                name = lib.mkOption { type = lib.types.str; };
                url = lib.mkOption { type = lib.types.str; };
                shortUrl = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                  description = "Where the same thing is on a device that uses the runner for dns.";
                };
                description = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                };
              };
            }
          );
        };
        statusFile = lib.mkOption {
          type = lib.types.path;
          default = "/run/kudzu/status.json";
          description = "What the page reads its status from. The reporter writes it.";
        };
        dnsCheckUrl = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "https://kudzu-check.holymike.com/";
          description = ''
            Something only a device that uses the runner for dns can load. The
            page offers the short names when it can, and says how to set dns
            up when it cannot. Unset, the page leaves short names out.
          '';
        };
        dashboardUrl = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "The dashboard that lists every site. Linked for a device that uses the runner for dns.";
        };
        httpsPort = lib.mkOption {
          type = lib.types.port;
          default = 8443;
          description = ''
            Local port the page answers https on, with the runner's own
            certificate. The hostname router sends <name>.local here.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        services.kudzu.mdns.names = [ host ];

        services.nginx = {
          enable = true;
          virtualHosts.${host} = {
            root = packages.kudzu-portal;
            locations."= /config.json" = file settings;
            locations."= /status.json" = file cfg.statusFile;

            # http for everyone, and https behind the hostname router
            listen = [
              {
                addr = "0.0.0.0";
                port = 80;
              }
              {
                addr = "[::]";
                port = 80;
              }
              {
                addr = "127.0.0.1";
                port = cfg.httpsPort;
                ssl = true;
              }
            ];
            addSSL = true;
            sslCertificate = "${stateDir}/cert.pem";
            sslCertificateKey = "${stateDir}/key.pem";
          };
        };

        networking.firewall.allowedTCPPorts = [ 80 ];

        systemd.services.kudzu-portal-certificate = {
          description = "Certificate for https://${host}";
          wantedBy = [ "multi-user.target" ];
          before = [ "nginx.service" ];
          requiredBy = [ "nginx.service" ];
          # each start checks whether the certificate is about to run out
          startAt = "weekly";
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${lib.getExe packages.kudzu-certificate} ${host}";
            # nginx reads the certificate when it starts or reloads. does
            # nothing while nginx is not up yet
            ExecStartPost = "+${pkgs.systemd}/bin/systemctl --no-block try-reload-or-restart nginx.service";
            User = config.services.nginx.user;
            Group = config.services.nginx.group;
            StateDirectory = "kudzu-portal";
            StateDirectoryMode = "0700";
            WorkingDirectory = stateDir;
          };
        };
      };
    };
}
