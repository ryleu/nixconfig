# the test script for test.nix, which sets RUNNER and SERVER to the addresses
# of those two machines before this runs. the client is a device on the same
# network as both

import json


def through(name):
    """curl for https://<name>.runner.kudzu.test, as if the runner's wildcard
    dns record sent every such name to the runner."""
    host = f"{name}.runner.kudzu.test"
    return f"curl -sS -k --max-time 10 --resolve {host}:443:{RUNNER} --resolve {host}:80:{RUNNER}"


start_all()
server.wait_for_unit("caddy.service")
server.wait_for_unit("kudzu-updater.service")
server.wait_for_open_port(443)
runner.wait_for_unit("nginx.service")
runner.wait_for_open_port(443)
client.wait_for_unit("multi-user.target")

with subtest("a site is reached through the runner by hostname"):
    out = client.wait_until_succeeds(f"{through('app')} https://app.runner.kudzu.test/x")
    assert "hello from app at /x" in out, out

with subtest("a site that is not exposed only answers without a runner in its name"):
    server.succeed("curl -sS -k --max-time 10 --resolve private.kudzu.test:443:127.0.0.1 https://private.kudzu.test/p | grep 'hello from app at /p'")
    server.fail("curl -sS -k --max-time 10 --resolve private.runner.kudzu.test:443:127.0.0.1 https://private.runner.kudzu.test/p")

with subtest("a trellis answers kudzu names over the tailnet, whatever is asked"):
    out = client.succeed(f"dig +short +time=2 +tries=1 A private.kudzu.test @{SERVER}")
    assert out.strip() == "100.64.0.9", out
    out = client.succeed(f"dig +time=2 +tries=1 AAAA private.kudzu.test @{SERVER}")
    assert "ANSWER: 0" in out, out
    out = client.succeed(f"dig +short +time=2 +tries=1 A elsewhere.example @{SERVER}")
    assert out.strip() == "10.7.7.7", out

with subtest("the runner does not hold the certificate"):
    # caddy's internal ca signed what the client sees
    out = client.succeed(f"{through('app')} -v https://app.runner.kudzu.test/ 2>&1")
    assert "Caddy Local Authority" in out, out
    # the only key on the runner is the one it signs kudzu.local with
    runner.fail("find / -xdev \\( -name '*.key' -o -name '*.pem' \\) -path '*kudzu*' -not -path '/var/lib/kudzu-portal/*' | grep .")

with subtest("a name with a dead trellis behind it still answers, every time"):
    for attempt in range(6):
        out = client.succeed(f"{through('spread')} --max-time 20 https://spread.runner.kudzu.test/spread")
        assert "hello from app at /spread" in out, out

with subtest("a name that is not routed is dropped"):
    client.fail(f"{through('nope')} https://nope.runner.kudzu.test/")

with subtest("plain http redirects to https"):
    out = client.succeed(f"{through('app')} -o /dev/null -w '%{{http_code}} %{{redirect_url}}' http://app.runner.kudzu.test/y")
    assert out == "301 https://app.runner.kudzu.test/y", out

with subtest("the runner's report sets its dns record"):
    runner.succeed("systemctl start kudzu-report.service")
    out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records?name=*.runner.kudzu.test'")
    assert f'"content": "{RUNNER}"' in out, out
    assert '"proxied": false' in out, out
    out = server.succeed("curl -sS http://127.0.0.1:8377/v1/status")
    assert f'"address": "{RUNNER}"' in out, out

with subtest("a second report changes nothing"):
    runner.succeed("systemctl start kudzu-report.service")
    out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records'")
    assert out.count('"id"') == 1, out

with subtest("a record that was removed behind the updater's back is put back"):
    server.succeed("curl -sS -X DELETE http://127.0.0.1:9000/zones/z1/dns_records/r1")
    runner.succeed("systemctl start kudzu-report.service")
    out = server.succeed("curl -sS 'http://127.0.0.1:9000/zones/z1/dns_records?name=*.runner.kudzu.test'")
    assert f'"content": "{RUNNER}"' in out, out

with subtest("kudzu.local serves the page and its script"):
    runner.wait_for_unit("kudzu-publish-kudzu.service")
    out = client.wait_until_succeeds("curl -sS --max-time 10 http://kudzu.local/")
    assert '<script src="page.js">' in out, out
    client.succeed("curl -sS --max-time 10 http://kudzu.local/page.js | grep -q 'config.json'")
    client.succeed("curl -sS --max-time 10 http://kudzu.local/page.css | grep -q 'color-scheme'")

with subtest("kudzu.local tells the page what this runner serves"):
    config = json.loads(client.succeed("curl -sS --max-time 10 http://kudzu.local/config.json"))
    assert config["runner"] == "runner", config
    assert config["checkUrl"] == "https://kudzu-check.kudzu.test/", config
    assert config["sites"] == [
        {
            "name": "app",
            "description": "An <app> for testing",
            "url": "https://app.runner.kudzu.test/",
            "shortUrl": "https://app.kudzu.test/",
        }
    ], config

with subtest("kudzu.local says what the runner last found"):
    out = client.succeed("curl -sS --max-time 10 http://kudzu.local/status.json")
    assert f'"address":"{RUNNER}"' in out, out
    assert '"reported":true' in out, out
    assert '"rebind":"unknown"' in out, out

with subtest("https://kudzu.local answers with the runner's own certificate"):
    client.fail("curl -sS --max-time 10 https://kudzu.local/")
    out = client.succeed("curl -sS -k -v --max-time 10 https://kudzu.local/ 2>&1")
    assert '<script src="page.js">' in out, out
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
    out = client.succeed(f"curl -sS -o /dev/null -w '%{{http_code}}' --max-time 10 http://{RUNNER}/")
    assert out == "301", out

with subtest("the runner answers the short names with itself"):
    runner.wait_for_unit("dnsmasq.service")
    out = client.wait_until_succeeds(f"dig +short +time=2 +tries=1 A app.kudzu.test @{RUNNER} | grep .")
    assert out.strip() == RUNNER, out

with subtest("the runner alone answers for the short names, whatever is asked"):
    out = client.succeed(f"dig +time=2 +tries=1 AAAA app.kudzu.test @{RUNNER}")
    assert "status: NOERROR" in out and "ANSWER: 0" in out, out
    out = client.succeed(f"dig +time=2 +tries=1 HTTPS app.kudzu.test @{RUNNER}")
    assert "ANSWER: 0" in out, out

with subtest("the runner passes other names to the lan's resolver"):
    out = client.succeed(f"dig +short +time=2 +tries=1 A printer.lan @{RUNNER}")
    assert out.strip() == "10.9.8.7", out

with subtest("the runner tells firefox to use the network's dns"):
    out = client.succeed(f"dig +time=2 +tries=1 A use-application-dns.net @{RUNNER}")
    assert "status: NXDOMAIN" in out, out

with subtest("a device that uses the runner for dns reaches a site by its short name"):
    out = client.succeed("curl -sS -k --max-time 10 https://app.kudzu.test/short")
    assert "hello from app at /short" in out, out

with subtest("the page's dns check answers on such a device, for any origin"):
    out = client.succeed("curl -sS -k -i --max-time 10 https://kudzu-check.kudzu.test/")
    assert "kudzu-dns-ok" in out, out
    assert "access-control-allow-origin: *" in out.lower(), out

with subtest("the runner says the network does not hand it out for dns"):
    out = client.succeed("curl -sS --max-time 10 http://kudzu.local/status.json")
    assert '"dns":false' in out, out

with subtest("a machine with a runner's name on another tailnet cannot report"):
    out = client.succeed(f"curl -sS -o /dev/null -w '%{{http_code}}' -X POST -d '{{\"address\": \"192.168.1.9\"}}' http://{SERVER}:8377/v1/report")
    assert out == "403", out

with subtest("a public address is refused"):
    out = runner.succeed(f"curl -sS -o /dev/null -w '%{{http_code}}' -X POST -d '{{\"address\": \"8.8.8.8\"}}' http://{SERVER}:8377/v1/report")
    assert out == "400", out
