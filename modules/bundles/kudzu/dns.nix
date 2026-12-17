# the runner as a lan's dns server. answers a short list of names with the runner's
# own lan address and passes everything else on, so <site>.<domain> reaches
# the runner on any network that uses it for dns
#
# a network opts in by handing out the runner's address as its dns server, or a
# single device by setting it by hand
#
# a plain nixos module with its own options. the kudzu bundle fills them in
{
  flake.modules.nixos.kudzu-dns =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.kudzu.dns;
      dir = "/run/kudzu-dns";

      # keeps the names on the runner's current lan address, and the first
      # upstream on the lan's own router so names only it knows still resolve
      track = pkgs.writeShellApplication {
        name = "kudzu-dns-track";
        runtimeInputs = with pkgs; [
          iproute2
          jq
          coreutils
          systemd
        ];
        text = ''
          names=(${lib.escapeShellArgs cfg.names})
          fallback=(${lib.escapeShellArgs cfg.fallback})

          # "<address> <gateway>" of the route out to the lan
          route() {
            ip -4 -j route get 1.1.1.1 2>/dev/null \
              | jq -r '.[0] | select(.dev != "tailscale0") | "\(.prefsrc // "") \(.gateway // "")"' || true
          }

          last=
          while true; do
            now=$(route)
            if [ "$now" != "$last" ] && [ -n "''${now%% *}" ]; then
              read -r address gateway <<<"$now"

              for name in "''${names[@]}"; do echo "$address $name"; done > ${dir}/hosts.new
              {
                [ -z "$gateway" ] || echo "nameserver $gateway"
                for server in "''${fallback[@]}"; do echo "nameserver $server"; done
              } > ${dir}/upstream.new
              mv ${dir}/hosts.new ${dir}/hosts
              mv ${dir}/upstream.new ${dir}/upstream

              # dnsmasq reads the names again on a hangup, and watches the
              # upstream file by itself
              systemctl kill --signal=HUP dnsmasq.service 2>/dev/null || true
              echo "answering ''${#names[@]} names with $address, passing the rest to ''${gateway:-the fallbacks}"
              last=$now
            fi
            sleep 2
          done
        '';
      };
    in
    {
      options.services.kudzu.dns = {
        enable = lib.mkEnableOption "the kudzu dns server";
        names = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          example = [ "amp.holymike.com" ];
          description = "Names answered with the runner's lan address. Everything else is passed on.";
        };
        fallback = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "1.1.1.1"
            "9.9.9.9"
          ];
          description = "Resolvers to use when the lan's router does not answer.";
        };
      };

      config = lib.mkIf cfg.enable {
        services.dnsmasq = {
          enable = true;
          # the runner keeps its own resolver. this one is for the lan
          resolveLocalQueries = false;
          settings = {
            # each lan address as it comes and goes, never the tailnet
            bind-dynamic = true;
            except-interface = [
              "lo"
              "tailscale0"
            ];

            no-hosts = true;
            addn-hosts = "${dir}/hosts";

            # the router first, then the fallbacks
            resolv-file = "${dir}/upstream";
            strict-order = true;
            # a router told to use the runner for its own lookups would send
            # every question round in a circle
            dns-loop-detect = true;

            cache-size = 2000;

            local = [
              # firefox stops using its own encrypted dns, which would skip
              # the runner, when the network says this name does not exist
              "/use-application-dns.net/"
              # .local is mdns's. answer "no such name" here and now, or
              # devices wait on the upstream before they try mdns
              "/local/"
            ]
            # the runner's own names are answered here and nowhere else. left
            # alone, dnsmasq passes on every question about them but the one
            # for an ipv4 address, and the public answer to the rest (ipv6,
            # https records) sends a device to the help page instead
            ++ map (name: "/${name}/") cfg.names;
          };
        };

        systemd.tmpfiles.rules = [
          "d ${dir} 0755 root root -"
          "f ${dir}/hosts 0644 root root -"
          "f ${dir}/upstream 0644 root root -"
        ];

        systemd.services.kudzu-dns-track = {
          description = "Keep kudzu's DNS answers on the runner's LAN address";
          wantedBy = [ "multi-user.target" ];
          after = [ "systemd-tmpfiles-setup.service" ];
          serviceConfig = {
            ExecStart = lib.getExe track;
            Restart = "always";
            RestartSec = 2;
          };
        };

        networking.firewall = {
          allowedUDPPorts = [ 53 ];
          allowedTCPPorts = [ 53 ];
        };
      };
    };
}
