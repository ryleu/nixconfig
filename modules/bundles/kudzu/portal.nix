# http://kudzu.local: the same name on every lan with a runner. lists what the
# runner serves and says whether its links work on this network. plain http and
# easy to spoof on a lan, so it is a signpost only: it never asks for a login
#
# browsers and phones that insist on https get the same page with a
# certificate the runner signs for itself. nobody can hold a trusted one for a
# .local name, so that is a warning to click through, which beats a dead
# connection. the key is worth nothing to a thief: no device trusts it
#
# the publisher is wizardwatch's, from their kudzu branch
#
# a plain nixos module with its own options. the kudzu bundle fills them in
{ config, ... }:
let
  inherit (config.helpers) kudzuLanAddress;
in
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
      host = "${cfg.name}.local";

      publish = pkgs.writeShellApplication {
        name = "kudzu-publish";
        runtimeInputs = [
          config.services.avahi.package
          (kudzuLanAddress pkgs)
        ];
        # runs until the address changes or the name is lost, and is then
        # restarted by systemd
        text = ''
          name=$1

          address() {
            local found
            read -r found _ < <(kudzu-lan-address) || true
            echo "''${found:-}"
          }

          current=$(address)
          if [ -z "$current" ]; then
            echo "waiting for a lan address"
            until current=$(address) && [ -n "$current" ]; do sleep 2; done
          fi

          avahi-publish --address --no-reverse "$name" "$current" &
          publisher=$!
          trap 'kill "$publisher" 2>/dev/null || true; wait "$publisher" || true' EXIT

          while kill -0 "$publisher" 2>/dev/null; do
            if [ "$(address)" != "$current" ]; then
              echo "the lan address is no longer $current"
              exit 0
            fi
            sleep 2
          done
          echo "$name is no longer published, is another runner using it?"
        '';
      };

      stateDir = "/var/lib/kudzu-portal";

      # makes the certificate on first start and again shortly before it runs
      # out. 820 days, since apple refuses anything longer than 825
      certificate = pkgs.writeShellApplication {
        name = "kudzu-portal-certificate";
        runtimeInputs = [ pkgs.openssl ];
        text = ''
          cd ${stateDir}
          if [ -s cert.pem ] && [ -s key.pem ] \
            && openssl x509 -in cert.pem -noout -checkend $((30 * 24 * 3600)) >/dev/null \
            && openssl x509 -in cert.pem -noout -checkhost ${lib.escapeShellArg host} | grep -q "does match"; then
            exit 0
          fi
          umask 077
          openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
            -days 820 -subj ${lib.escapeShellArg "/CN=${host}"} \
            -addext ${lib.escapeShellArg "subjectAltName=DNS:${host}"} \
            -addext "extendedKeyUsage=serverAuth" \
            -keyout key.pem.new -out cert.pem.new
          mv key.pem.new key.pem
          mv cert.pem.new cert.pem
          echo "made a certificate for ${host}"
        '';
      };

      escape = lib.escapeXML;

      page = pkgs.writeTextDir "index.html" ''
        <!doctype html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>kudzu: ${escape cfg.runner}</title>
        <style>
          :root { color-scheme: light dark; --dim: #666; --line: #ccc; --ok: #2a7d3f; --bad: #b3261e; }
          @media (prefers-color-scheme: dark) { :root { --dim: #aaa; --line: #444; --ok: #7bd88f; --bad: #ff8a80; } }
          body { font: 16px/1.5 system-ui, sans-serif; max-width: 36rem; margin: 2rem auto; padding: 0 1rem; }
          h1 { font-size: 1.4rem; margin-bottom: 0; }
          .dim { color: var(--dim); }
          ul { list-style: none; padding: 0; }
          li { border-top: 1px solid var(--line); padding: .7rem 0; }
          li a { font-weight: 600; word-break: break-all; }
          #status { border: 1px solid var(--line); border-radius: .5rem; padding: .7rem 1rem; }
          .ok { color: var(--ok); } .bad { color: var(--bad); }
        </style>
        </head>
        <body>
        <h1>kudzu</h1>
        <p class="dim">This network's runner is <strong>${escape cfg.runner}</strong>.</p>

        <p id="status" class="dim">Checking this network&hellip;</p>
        <p id="setup" class="dim" hidden></p>
        ${lib.optionalString (cfg.dashboardUrl != null) ''
          <p id="dashboard" hidden><a href="${escape cfg.dashboardUrl}">Open the dashboard</a>, which lists everything on the tailnet.</p>
        ''}

        <h2>Services</h2>
        ${
          if cfg.sites == [ ] then
            ''<p class="dim">Nothing is shared through this runner yet.</p>''
          else
            ''
              <ul>
              ${lib.concatMapStrings (site: ''
                <li>
                  <a href="${escape site.url}"${
                    lib.optionalString (site.shortUrl != null) " data-short=\"${escape site.shortUrl}\""
                  }>${escape site.name}</a>
                  ${lib.optionalString (site.description != "") "<br>${escape site.description}"}
                  <br><span class="dim">${escape site.url}</span>
                </li>
              '') cfg.sites}
              </ul>
            ''
        }

        <script>
          const check = ${builtins.toJSON cfg.dnsCheckUrl};
          const domain = ${builtins.toJSON cfg.domain};
          const links = {
            ok: ["ok", "The links below work on this network."],
            stale: ["dim", "This runner's address just changed. The links below should work again within a few minutes."],
            blocked: ["bad", "This network's DNS is blocking the links below."],
            unknown: ["dim", "This runner could not check whether the links below work on this network."],
          };

          // whether the device showing this page asks the runner for names: only
          // the runner answers the check name with itself
          async function usesRunner() {
            if (!check) return false;
            try {
              const response = await fetch(check, { cache: "no-store", signal: AbortSignal.timeout(4000) });
              return (await response.text()).startsWith("kudzu-dns-ok");
            } catch {
              return false;
            }
          }

          async function show() {
            const line = document.getElementById("status");
            const setup = document.getElementById("setup");
            const status = await fetch("/status.json", { cache: "no-store" })
              .then((response) => response.json())
              .catch(() => null);

            if (await usesRunner()) {
              for (const link of document.querySelectorAll("a[data-short]")) {
                link.href = link.dataset.short;
                link.parentElement.querySelector("span").textContent = link.dataset.short;
              }
              line.className = "ok";
              line.textContent = "This device uses this runner for DNS, so the short names below work.";
              const dashboard = document.getElementById("dashboard");
              if (dashboard) dashboard.hidden = false;
              return;
            }

            if (!status) {
              line.textContent = "This runner has not checked this network yet.";
              return;
            }
            const [kind, text] = links[status.rebind] || links.unknown;
            line.className = kind;
            line.textContent = text;

            if (!check) return;
            setup.hidden = false;
            setup.textContent = status.dns
              ? "This network hands out this runner as its DNS server, but this device is not using it. "
                + "Private DNS, a VPN or iCloud Private Relay on the device will do that."
              : "For short names like amp." + domain + ", set the DNS server to " + status.address
                + ": on the router for every device here, or on this device alone. "
                + "Give the runner a fixed address on the router first.";
          }
          show();
        </script>
        </body>
        </html>
      '';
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
        assertions = [
          {
            assertion = cfg.name != config.networking.hostName;
            message = "kudzu: the portal's name is the machine's own name, which avahi already announces";
          }
        ];

        services.nginx = {
          enable = true;
          virtualHosts.${host} = {
            root = page;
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
            locations."= /status.json" = {
              alias = cfg.statusFile;
              extraConfig = ''
                default_type application/json;
                add_header Cache-Control no-store;
              '';
            };
          };
        };

        networking.firewall.allowedTCPPorts = [ 80 ];

        services.avahi = {
          enable = true;
          openFirewall = true;
          settings.publish = {
            disable-publishing = false;
            publish-addresses = true;
            disable-user-service-publishing = false;
          };
        };

        systemd.services = {
          kudzu-portal-certificate = {
            description = "Certificate for https://${host}";
            wantedBy = [ "multi-user.target" ];
            before = [ "nginx.service" ];
            requiredBy = [ "nginx.service" ];
            # each start checks whether the certificate is about to run out
            startAt = "weekly";
            serviceConfig = {
              Type = "oneshot";
              ExecStart = lib.getExe certificate;
              # nginx reads the certificate when it starts or reloads. does
              # nothing while nginx is not up yet
              ExecStartPost = "+${pkgs.systemd}/bin/systemctl --no-block try-reload-or-restart nginx.service";
              User = config.services.nginx.user;
              Group = config.services.nginx.group;
              StateDirectory = "kudzu-portal";
              StateDirectoryMode = "0700";
            };
          };

          # stays down after a crash otherwise, and the name with it
          avahi-daemon.serviceConfig = {
            Restart = "always";
            RestartSec = 1;
            # it refuses to start if this is left over from a crash, and is
            # not allowed to remove it
            ExecStartPre = "+${pkgs.coreutils}/bin/rm -f /run/avahi-daemon/pid";
          };

          kudzu-publish = {
            description = "Publish ${host} on the LAN";
            wantedBy = [ "multi-user.target" ];
            after = [ "avahi-daemon.service" ];
            # not bindsTo, which would not come back after avahi does
            wants = [ "avahi-daemon.service" ];
            # the name can be taken or an address missing for any length of time
            startLimitIntervalSec = 0;
            serviceConfig = {
              ExecStart = "${lib.getExe publish} ${host}";
              Restart = "always";
              RestartSec = 1;
              DynamicUser = true;
              # avahi-publish crashes when a name is taken. don't fill the sd card
              LimitCORE = 0;
            };
          };
        };
      };
    };
}
