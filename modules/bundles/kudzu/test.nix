# a client, a runner and a server in vms, on one network:
#
#   nix build .#checks.x86_64-linux.kudzu -L
#
# stands in for the real thing with caddy's internal ca for certificates, a
# fake cloudflare api and a fake `tailscale whois`
{ config, ... }:
let
  parts = config.flake.modules.nixos;
in
{
  perSystem =
    { pkgs, ... }:
    {
      checks.kudzu = pkgs.testers.runNixOSTest {
        name = "kudzu";

        nodes = {
          server =
            { nodes, pkgs, ... }:
            {
              imports = [
                parts.kudzu-serve
                parts.kudzu-updater
                parts.kudzu-trellis-dns
              ];

              networking.firewall.allowedTCPPorts = [ 443 ];

              services.kudzu = {
                serve = {
                  enable = true;
                  domain = "kudzu.test";
                  checkName = "kudzu-check";
                  runners = [ "runner" ];
                  tls = "issuer internal";
                  sites = {
                    app = {
                      upstream = "localhost:8000";
                      exposed = true;
                    };
                    spread = {
                      upstream = "localhost:8000";
                      exposed = true;
                    };
                    # for the tailnet only
                    private.upstream = "localhost:8000";
                  };
                };
                # stands in for the tailnet. the name is one the runner's
                # dns part of the test does not use
                trellisDns = {
                  enable = true;
                  interface = "eth1";
                  # what public dns would say about the name: somewhere else
                  upstream = [ nodes.client.networking.primaryIPAddress ];
                  answers."private.kudzu.test" = [ "100.64.0.9" ];
                };
                updater = {
                  enable = true;
                  domain = "kudzu.test";
                  runners = [ "runner" ];
                  interface = "eth1";
                  tailnet = "example.ts.net";
                  environmentFile = pkgs.writeText "token" "CLOUDFLARE_API_TOKEN=not-a-real-token";
                  apiBase = "http://127.0.0.1:9000";
                  # the runner's address is a machine called runner on this
                  # tailnet. every other address is one with the same name
                  # that was shared in from another tailnet
                  tailscale = pkgs.writeShellScriptBin "tailscale" ''
                    if [ "$3" = ${nodes.runner.networking.primaryIPAddress} ]; then
                      echo '{"Node": {"Name": "runner.example.ts.net."}}'
                    else
                      echo '{"Node": {"Name": "runner.elsewhere.ts.net."}}'
                    fi
                  '';
                };
              };

              # the lan's own resolver, which the runner passes other names to.
              # the runner's default route points here
              services.dnsmasq = {
                enable = true;
                resolveLocalQueries = false;
                settings = {
                  no-resolv = true;
                  address = [
                    "/printer.lan/10.9.8.7"
                    # what public dns says about a short name: somewhere else
                    "/app.kudzu.test/fd00::1"
                    "/app.kudzu.test/10.1.1.1"
                  ];
                };
              };
              networking.firewall.allowedUDPPorts = [ 53 ];

              # ask cloudflare on every report, so the test need not wait
              systemd.services.kudzu-updater.environment.KUDZU_RECHECK = "0";

              # the service behind the sites
              services.caddy.virtualHosts."http://:8000".extraConfig = ''
                respond "hello from app at {path}"
              '';

              systemd.services.fake-cloudflare = {
                wantedBy = [ "multi-user.target" ];
                before = [ "kudzu-updater.service" ];
                serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 ${./fake-cloudflare.py} 9000";
              };
            };

          runner =
            { nodes, pkgs, ... }:
            let
              server = nodes.server.networking.primaryIPAddress;
            in
            {
              imports = [
                parts.kudzu-router
                parts.kudzu-reporter
                parts.kudzu-portal
                parts.kudzu-dns
              ];

              environment.systemPackages = [ pkgs.openssl ];

              # the reporter reads its lan address off the default route
              networking.defaultGateway = {
                address = server;
                interface = "eth1";
              };

              services.kudzu = {
                router = {
                  enable = true;
                  routes = {
                    "app.runner.kudzu.test" = [ "${server}:443" ];
                    "kudzu.local" = [ "127.0.0.1:8443" ];
                    # two trellises, and nothing is at the first
                    "spread.runner.kudzu.test" = [
                      "192.168.1.250:443"
                      "${server}:443"
                    ];
                    "app.kudzu.test" = [ "${server}:443" ];
                    "kudzu-check.kudzu.test" = [ "${server}:443" ];
                  };
                };
                reporter = {
                  enable = true;
                  domain = "kudzu.test";
                  updaters = [ "http://${server}:8377" ];
                };
                dns = {
                  enable = true;
                  names = [
                    "app.kudzu.test"
                    "kudzu-check.kudzu.test"
                  ];
                  # nothing in the test answers these
                  fallback = [ ];
                };
                portal = {
                  enable = true;
                  domain = "kudzu.test";
                  dnsCheckUrl = "https://kudzu-check.kudzu.test/";
                  sites = [
                    {
                      name = "app";
                      url = "https://app.runner.kudzu.test/";
                      shortUrl = "https://app.kudzu.test/";
                      description = "An <app> for testing";
                    }
                  ];
                };
              };
            };

          # finds kudzu.local the way a laptop or phone would
          client =
            { nodes, pkgs, ... }:
            {
              services.avahi = {
                enable = true;
                nssmdns4 = true;
              };
              # a device that was told to use the runner for dns
              networking.nameservers = [ nodes.runner.networking.primaryIPAddress ];

              # and, for the trellis's dns, the public resolver it passes
              # other questions to
              services.dnsmasq = {
                enable = true;
                resolveLocalQueries = false;
                settings = {
                  no-resolv = true;
                  address = [
                    "/private.kudzu.test/fd00::2"
                    "/elsewhere.example/10.7.7.7"
                  ];
                };
              };
              networking.firewall.allowedUDPPorts = [ 53 ];
              environment.systemPackages = [ pkgs.dig ];
            };
        };

        testScript =
          { nodes, ... }:
          let
            runner = nodes.runner.networking.primaryIPAddress;
            # every name resolves to the runner, as the wildcard record would
            curl =
              name:
              "curl -sS -k --max-time 10 --resolve ${name}.runner.kudzu.test:443:${runner} --resolve ${name}.runner.kudzu.test:80:${runner}";
          in
          ''
            start_all()
            server.wait_for_unit("caddy.service")
            server.wait_for_unit("kudzu-updater.service")
            server.wait_for_open_port(443)
            runner.wait_for_unit("nginx.service")
            runner.wait_for_open_port(443)
            client.wait_for_unit("multi-user.target")

            with subtest("a site is reached through the runner by hostname"):
                out = client.wait_until_succeeds("${curl "app"} https://app.runner.kudzu.test/x")
                assert "hello from app at /x" in out, out

            with subtest("a site that is not exposed only answers without a runner in its name"):
                server.succeed("curl -sS -k --max-time 10 --resolve private.kudzu.test:443:127.0.0.1 https://private.kudzu.test/p | grep 'hello from app at /p'")
                server.fail("curl -sS -k --max-time 10 --resolve private.runner.kudzu.test:443:127.0.0.1 https://private.runner.kudzu.test/p")

            with subtest("a trellis answers kudzu names over the tailnet, whatever is asked"):
                out = client.succeed("dig +short +time=2 +tries=1 A private.kudzu.test @${nodes.server.networking.primaryIPAddress}")
                assert out.strip() == "100.64.0.9", out
                out = client.succeed("dig +time=2 +tries=1 AAAA private.kudzu.test @${nodes.server.networking.primaryIPAddress}")
                assert "ANSWER: 0" in out, out
                out = client.succeed("dig +short +time=2 +tries=1 A elsewhere.example @${nodes.server.networking.primaryIPAddress}")
                assert out.strip() == "10.7.7.7", out

            with subtest("the runner does not hold the certificate"):
                # caddy's internal ca signed what the client sees
                out = client.succeed("${curl "app"} -v https://app.runner.kudzu.test/ 2>&1")
                assert "Caddy Local Authority" in out, out
                # the only key on the runner is the one it signs kudzu.local with
                runner.fail("find / -xdev \\( -name '*.key' -o -name '*.pem' \\) -path '*kudzu*' -not -path '/var/lib/kudzu-portal/*' | grep .")

            with subtest("a name with a dead trellis behind it still answers, every time"):
                for attempt in range(6):
                    out = client.succeed("${curl "spread"} --max-time 20 https://spread.runner.kudzu.test/spread")
                    assert "hello from app at /spread" in out, out

            with subtest("a name that is not routed is dropped"):
                client.fail("${curl "nope"} https://nope.runner.kudzu.test/")

            with subtest("plain http redirects to https"):
                out = client.succeed("${curl "app"} -o /dev/null -w '%{http_code} %{redirect_url}' http://app.runner.kudzu.test/y")
                assert out == "301 https://app.runner.kudzu.test/y", out

            with subtest("the runner's report sets its dns record"):
                runner.succeed("systemctl start kudzu-report.service")
                out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records?name=*.runner.kudzu.test'")
                assert '"content": "${runner}"' in out, out
                assert '"proxied": false' in out, out
                out = server.succeed("curl -sS http://127.0.0.1:8377/v1/status")
                assert '"address": "${runner}"' in out, out

            with subtest("a second report changes nothing"):
                runner.succeed("systemctl start kudzu-report.service")
                out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records'")
                assert out.count('"id"') == 1, out

            with subtest("a record that was removed behind the updater's back is put back"):
                server.succeed("curl -sS -X DELETE http://127.0.0.1:9000/zones/z1/dns_records/r1")
                runner.succeed("systemctl start kudzu-report.service")
                out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records?name=*.runner.kudzu.test'")
                assert '"content": "${runner}"' in out, out

            with subtest("kudzu.local lists the runner's services"):
                runner.wait_for_unit("kudzu-publish.service")
                out = client.wait_until_succeeds("curl -sS --max-time 10 http://kudzu.local/")
                assert 'href="https://app.runner.kudzu.test/"' in out, out
                assert "An &lt;app&gt; for testing" in out, out
                assert "<strong>runner</strong>" in out, out

            with subtest("kudzu.local says what the runner last found"):
                out = client.succeed("curl -sS --max-time 10 http://kudzu.local/status.json")
                assert '"address":"${runner}"' in out, out
                assert '"reported":true' in out, out
                assert '"rebind":"unknown"' in out, out

            with subtest("https://kudzu.local answers with the runner's own certificate"):
                client.fail("curl -sS --max-time 10 https://kudzu.local/")
                out = client.succeed("curl -sS -k -v --max-time 10 https://kudzu.local/ 2>&1")
                assert "<strong>runner</strong>" in out, out
                assert "subject: CN=kudzu.local" in out, out
                assert "issuer: CN=kudzu.local" in out, out
                runner.succeed("openssl x509 -in /var/lib/kudzu-portal/cert.pem -noout -checkhost kudzu.local | grep 'does match'")

            with subtest("the certificate is kept across restarts"):
                before = runner.succeed("sha256sum /var/lib/kudzu-portal/cert.pem")
                runner.succeed("systemctl restart kudzu-portal-certificate.service nginx.service")
                runner.wait_for_open_port(80)
                runner.wait_for_open_port(443)
                assert before == runner.succeed("sha256sum /var/lib/kudzu-portal/cert.pem")

            with subtest("any other name on port 80 still redirects"):
                out = client.succeed("curl -sS -o /dev/null -w '%{http_code}' --max-time 10 http://${runner}/")
                assert out == "301", out

            with subtest("the runner answers the short names with itself"):
                runner.wait_for_unit("dnsmasq.service")
                out = client.wait_until_succeeds("dig +short +time=2 +tries=1 A app.kudzu.test @${runner} | grep .")
                assert out.strip() == "${runner}", out

            with subtest("the runner alone answers for the short names, whatever is asked"):
                out = client.succeed("dig +time=2 +tries=1 AAAA app.kudzu.test @${runner}")
                assert "status: NOERROR" in out and "ANSWER: 0" in out, out
                out = client.succeed("dig +time=2 +tries=1 HTTPS app.kudzu.test @${runner}")
                assert "ANSWER: 0" in out, out

            with subtest("the runner passes other names to the lan's resolver"):
                out = client.succeed("dig +short +time=2 +tries=1 A printer.lan @${runner}")
                assert out.strip() == "10.9.8.7", out

            with subtest("the runner tells firefox to use the network's dns"):
                out = client.succeed("dig +time=2 +tries=1 A use-application-dns.net @${runner}")
                assert "status: NXDOMAIN" in out, out

            with subtest("a device that uses the runner for dns reaches a site by its short name"):
                out = client.succeed("curl -sS -k --max-time 10 https://app.kudzu.test/short")
                assert "hello from app at /short" in out, out

            with subtest("the page's dns check answers on such a device, for any origin"):
                out = client.succeed("curl -sS -k -i --max-time 10 https://kudzu-check.kudzu.test/")
                assert "kudzu-dns-ok" in out, out
                assert "access-control-allow-origin: *" in out.lower(), out

            with subtest("the page carries the short links and how to check for them"):
                out = client.succeed("curl -sS --max-time 10 http://kudzu.local/")
                assert 'data-short="https://app.kudzu.test/"' in out, out
                assert 'const check = "https://kudzu-check.kudzu.test/";' in out, out
                out = client.succeed("curl -sS --max-time 10 http://kudzu.local/status.json")
                assert '"dns":false' in out, out

            with subtest("a machine with a runner's name on another tailnet cannot report"):
                out = client.succeed("curl -sS -o /dev/null -w '%{http_code}' -X POST -d '{\"address\": \"192.168.1.9\"}' http://${nodes.server.networking.primaryIPAddress}:8377/v1/report")
                assert out == "403", out

            with subtest("a public address is refused"):
                out = runner.succeed("curl -sS -o /dev/null -w '%{http_code}' -X POST -d '{\"address\": \"8.8.8.8\"}' http://${nodes.server.networking.primaryIPAddress}:8377/v1/report")
                assert out == "400", out
          '';
      };
    };
}
