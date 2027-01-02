# a client, a vine and a server in vms, on one network:
#
#   nix build .#checks.x86_64-linux.kudzu -L
#
# stands in for the real thing with caddy's internal ca for certificates, a
# fake cloudflare api and a fake `tailscale whois`. the script is test.py
{ pkgs, modules }:
pkgs.testers.runNixOSTest {
  name = "kudzu";

  nodes = {
    server =
      { nodes, pkgs, ... }:
      {
        imports = [
          modules.serve
          modules.updater
          modules.crown-dns
        ];

        networking.firewall.allowedTCPPorts = [ 443 ];

        services.kudzu = {
          serve = {
            enable = true;
            domain = "kudzu.test";
            checkName = "kudzu-check";
            vines = [ "vine" ];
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
          # stands in for the tailnet. the name is one the vine's
          # dns part of the test does not use
          crownDns = {
            enable = true;
            interface = "eth1";
            # what public dns would say about the name: somewhere else
            upstream = [ nodes.client.networking.primaryIPAddress ];
            answers."private.kudzu.test" = [ "100.64.0.9" ];
          };
          updater = {
            enable = true;
            domain = "kudzu.test";
            vines = [ "vine" ];
            interface = "eth1";
            tailnet = "example.ts.net";
            environmentFile = pkgs.writeText "token" "CLOUDFLARE_API_TOKEN=not-a-real-token";
            apiBase = "http://127.0.0.1:9000";
            # the vine's address is a machine called vine on this
            # tailnet. every other address is one with the same name
            # that was shared in from another tailnet
            tailscale = pkgs.writeShellScriptBin "tailscale" ''
              if [ "$3" = ${nodes.vine.networking.primaryIPAddress} ]; then
                echo '{"Node": {"Name": "vine.example.ts.net."}}'
              else
                echo '{"Node": {"Name": "vine.elsewhere.ts.net."}}'
              fi
            '';
          };
        };

        # the lan's own resolver, which the vine passes other names to.
        # the vine's default route points here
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

    vine =
      { nodes, pkgs, ... }:
      let
        server = nodes.server.networking.primaryIPAddress;
      in
      {
        imports = [
          modules.router
          modules.reporter
          modules.portal
          modules.mdns
          modules.dns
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
              "app.vine.kudzu.test" = [ "${server}:443" ];
              "kudzu.local" = [ "127.0.0.1:8443" ];
              # two crowns, and nothing is at the first
              "spread.vine.kudzu.test" = [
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
                url = "https://app.vine.kudzu.test/";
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
        # a device that was told to use the vine for dns
        networking.nameservers = [ nodes.vine.networking.primaryIPAddress ];

        # and, for the crown's dns, the public resolver it passes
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
    ''
      VINE = "${nodes.vine.networking.primaryIPAddress}"
      SERVER = "${nodes.server.networking.primaryIPAddress}"
    ''
    + builtins.readFile ./test.py;
}
