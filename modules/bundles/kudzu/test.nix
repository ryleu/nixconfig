# a client, a box and a server in vms, on one network:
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
              ];

              networking.firewall.allowedTCPPorts = [ 443 ];

              services.kudzu = {
                serve = {
                  enable = true;
                  name = "server";
                  domain = "kudzu.test";
                  boxes = [ "box" ];
                  tls = "issuer internal";
                  shortNames = true;
                  root = "localhost:8000";
                  sites = {
                    app.upstream = "localhost:8000";
                    pathed = {
                      upstream = "localhost:8000";
                      redirectTo = "/_/pathed/";
                    };
                  };
                };
                updater = {
                  enable = true;
                  domain = "kudzu.test";
                  boxes = [ "box" ];
                  interface = "eth1";
                  environmentFile = pkgs.writeText "token" "CLOUDFLARE_API_TOKEN=not-a-real-token";
                  apiBase = "http://127.0.0.1:9000";
                  # only the box's address is a tailnet machine called box
                  tailscale = pkgs.writeShellScriptBin "tailscale" ''
                    [ "$3" = ${nodes.box.networking.primaryIPAddress} ] || exit 1
                    echo '{"Node": {"Name": "box.example.ts.net."}}'
                  '';
                };
              };

              # the lan's own resolver, which the box passes other names to.
              # the box's default route points here
              services.dnsmasq = {
                enable = true;
                resolveLocalQueries = false;
                settings = {
                  no-resolv = true;
                  address = "/printer.lan/10.9.8.7";
                };
              };
              networking.firewall.allowedUDPPorts = [ 53 ];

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

          box =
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
                    "app.box.kudzu.test" = "${server}:443";
                    "pathed.box.kudzu.test" = "${server}:443";
                    "server.box.kudzu.test" = "${server}:443";
                    "kudzu.local" = "127.0.0.1:8443";
                    "app.kudzu.test" = "${server}:443";
                    "kudzu-check.kudzu.test" = "${server}:443";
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
                      url = "https://app.box.kudzu.test/";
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
              # a device that was told to use the box for dns
              networking.nameservers = [ nodes.box.networking.primaryIPAddress ];
              environment.systemPackages = [ pkgs.dig ];
            };
        };

        testScript =
          { nodes, ... }:
          let
            box = nodes.box.networking.primaryIPAddress;
            # every name resolves to the box, as the wildcard record would
            curl =
              name:
              "curl -sS -k --max-time 10 --resolve ${name}.box.kudzu.test:443:${box} --resolve ${name}.box.kudzu.test:80:${box}";
          in
          ''
            start_all()
            server.wait_for_unit("caddy.service")
            server.wait_for_unit("kudzu-updater.service")
            server.wait_for_open_port(443)
            box.wait_for_unit("nginx.service")
            box.wait_for_open_port(443)
            client.wait_for_unit("multi-user.target")

            with subtest("a site is reached through the box by hostname"):
                out = client.wait_until_succeeds("${curl "app"} https://app.box.kudzu.test/x")
                assert "hello from app at /x" in out, out

            with subtest("the server's own name answers with its front page"):
                out = client.succeed("${curl "server"} https://server.box.kudzu.test/front")
                assert "hello from app at /front" in out, out

            with subtest("a site that needs its path is sent there"):
                out = client.succeed("${curl "pathed"} -o /dev/null -w '%{http_code} %{redirect_url}' https://pathed.box.kudzu.test/")
                assert out == "302 https://pathed.box.kudzu.test/_/pathed/", out

            with subtest("the box does not hold the certificate"):
                # caddy's internal ca signed what the client sees
                out = client.succeed("${curl "app"} -v https://app.box.kudzu.test/ 2>&1")
                assert "Caddy Local Authority" in out, out
                # the only key on the box is the one it signs kudzu.local with
                box.fail("find / -xdev \\( -name '*.key' -o -name '*.pem' \\) -path '*kudzu*' -not -path '/var/lib/kudzu-portal/*' | grep .")

            with subtest("a name that is not routed is dropped"):
                client.fail("${curl "nope"} https://nope.box.kudzu.test/")

            with subtest("plain http redirects to https"):
                out = client.succeed("${curl "app"} -o /dev/null -w '%{http_code} %{redirect_url}' http://app.box.kudzu.test/y")
                assert out == "301 https://app.box.kudzu.test/y", out

            with subtest("the box's report sets its dns record"):
                box.succeed("systemctl start kudzu-report.service")
                out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records?name=*.box.kudzu.test'")
                assert '"content": "${box}"' in out, out
                assert '"proxied": false' in out, out
                out = server.succeed("curl -sS http://127.0.0.1:8377/v1/status")
                assert '"address": "${box}"' in out, out

            with subtest("a second report changes nothing"):
                box.succeed("systemctl start kudzu-report.service")
                out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records'")
                assert out.count('"id"') == 1, out

            with subtest("kudzu.local lists the box's services"):
                box.wait_for_unit("kudzu-publish.service")
                out = client.wait_until_succeeds("curl -sS --max-time 10 http://kudzu.local/")
                assert 'href="https://app.box.kudzu.test/"' in out, out
                assert "An &lt;app&gt; for testing" in out, out
                assert "<strong>box</strong>" in out, out

            with subtest("kudzu.local says what the box last found"):
                out = client.succeed("curl -sS --max-time 10 http://kudzu.local/status.json")
                assert '"address":"${box}"' in out, out
                assert '"reported":true' in out, out
                assert '"rebind":"unknown"' in out, out

            with subtest("https://kudzu.local answers with the box's own certificate"):
                client.fail("curl -sS --max-time 10 https://kudzu.local/")
                out = client.succeed("curl -sS -k -v --max-time 10 https://kudzu.local/ 2>&1")
                assert "<strong>box</strong>" in out, out
                assert "subject: CN=kudzu.local" in out, out
                assert "issuer: CN=kudzu.local" in out, out
                box.succeed("openssl x509 -in /var/lib/kudzu-portal/cert.pem -noout -checkhost kudzu.local | grep 'does match'")

            with subtest("the certificate is kept across restarts"):
                before = box.succeed("sha256sum /var/lib/kudzu-portal/cert.pem")
                box.succeed("systemctl restart kudzu-portal-certificate.service nginx.service")
                box.wait_for_open_port(80)
                box.wait_for_open_port(443)
                assert before == box.succeed("sha256sum /var/lib/kudzu-portal/cert.pem")

            with subtest("any other name on port 80 still redirects"):
                out = client.succeed("curl -sS -o /dev/null -w '%{http_code}' --max-time 10 http://${box}/")
                assert out == "301", out

            with subtest("the box answers the short names with itself"):
                box.wait_for_unit("dnsmasq.service")
                out = client.wait_until_succeeds("dig +short +time=2 +tries=1 A app.kudzu.test @${box} | grep .")
                assert out.strip() == "${box}", out

            with subtest("the box passes other names to the lan's resolver"):
                out = client.succeed("dig +short +time=2 +tries=1 A printer.lan @${box}")
                assert out.strip() == "10.9.8.7", out

            with subtest("the box tells firefox to use the network's dns"):
                out = client.succeed("dig +time=2 +tries=1 A use-application-dns.net @${box}")
                assert "status: NXDOMAIN" in out, out

            with subtest("a device that uses the box for dns reaches a site by its short name"):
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

            with subtest("a machine that is not a box cannot report"):
                out = client.succeed("curl -sS -o /dev/null -w '%{http_code}' -X POST -d '{\"address\": \"192.168.1.9\"}' http://${nodes.server.networking.primaryIPAddress}:8377/v1/report")
                assert out == "403", out

            with subtest("a public address is refused"):
                out = box.succeed("curl -sS -o /dev/null -w '%{http_code}' -X POST -d '{\"address\": \"8.8.8.8\"}' http://${nodes.server.networking.primaryIPAddress}:8377/v1/report")
                assert out == "400", out
          '';
      };
    };
}
