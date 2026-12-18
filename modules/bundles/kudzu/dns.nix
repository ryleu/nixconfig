# the runner as a lan's dns server. answers a short list of names with the runner's
# own lan address and passes everything else on, so <site>.<domain> reaches
# the runner on any network that uses it for dns
#
# a network opts in by handing out the runner's address as its dns server, or a
# single device by setting it by hand
#
# a plain nixos module with its own options. kudzu-runner fills them in
{ inputs, ... }:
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
      packages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
      dir = "/run/kudzu-dns";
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
          environment = {
            KUDZU_DNS_DIR = dir;
            KUDZU_DNS_NAMES = lib.concatStringsSep " " cfg.names;
            KUDZU_DNS_FALLBACK = lib.concatStringsSep " " cfg.fallback;
          };
          serviceConfig = {
            ExecStart = lib.getExe packages.kudzu-dns-track;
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
