# http://kudzu.local: the same name on every lan with a box. lists what the
# box serves and says whether its links work on this network. plain http and
# easy to spoof on a lan, so it is a signpost only: it never asks for a login
#
# the publisher is wizardwatch's, from their kudzu branch
#
# a plain nixos module with its own options. the kudzu bundle fills them in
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
          pkgs.iproute2
          pkgs.jq
        ];
        # runs until the address changes or the name is lost, and is then
        # restarted by systemd
        text = ''
          name=$1

          # the lan address is the one the default route leaves from
          address() {
            ip -4 -j route get 1.1.1.1 2>/dev/null \
              | jq -r '.[0] | select(.dev != "tailscale0") | .prefsrc // empty' || true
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
          echo "$name is no longer published, is another box using it?"
        '';
      };

      escape = lib.escapeXML;

      page = pkgs.writeTextDir "index.html" ''
        <!doctype html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>kudzu: ${escape cfg.box}</title>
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
        <p class="dim">This network's box is <strong>${escape cfg.box}</strong>.</p>

        <p id="status" class="dim">Checking this network&hellip;</p>

        <h2>Services</h2>
        ${
          if cfg.sites == [ ] then
            ''<p class="dim">Nothing is shared through this box yet.</p>''
          else
            ''
              <ul>
              ${lib.concatMapStrings (site: ''
                <li>
                  <a href="${escape site.url}">${escape site.name}</a>
                  ${lib.optionalString (site.description != "") "<br>${escape site.description}"}
                  <br><span class="dim">${escape site.url}</span>
                </li>
              '') cfg.sites}
              </ul>
            ''
        }

        <script>
          const says = {
            ok: ["ok", "The links below work on this network."],
            stale: ["dim", "This box's address just changed. The links below should work again within a few minutes."],
            blocked: ["bad", "This network's DNS is blocking the links below. Ask whoever runs the network to allow private addresses for ${escape cfg.domain} (DNS rebinding protection)."],
            unknown: ["dim", "This box could not check whether the links below work on this network."],
          };
          fetch("/status.json", { cache: "no-store" })
            .then((response) => response.json())
            .then((status) => {
              const [kind, text] = says[status.rebind] || says.unknown;
              const box = document.getElementById("status");
              box.className = kind;
              box.textContent = text;
            })
            .catch(() => {
              document.getElementById("status").textContent = "This box has not checked this network yet.";
            });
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
        box = lib.mkOption {
          type = lib.types.str;
          default = config.networking.hostName;
          description = "This box's name, shown on the page.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          description = "Domain the box's hostnames are under, named in the page's advice.";
        };
        sites = lib.mkOption {
          default = [ ];
          description = "What the page lists, in order.";
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                name = lib.mkOption { type = lib.types.str; };
                url = lib.mkOption { type = lib.types.str; };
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
