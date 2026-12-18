# the dns updater. takes lan addresses from runners over the tailnet and keeps
# each runner's wildcard record in cloudflare on it. holds no state, so it can
# run on more than one server
#
# a plain nixos module with its own options. kudzu-trellis fills them in
{ inputs, ... }:
{
  flake.modules.nixos.kudzu-updater =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.kudzu.updater;
      packages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      options.services.kudzu.updater = {
        enable = lib.mkEnableOption "the kudzu dns updater";
        domain = lib.mkOption {
          type = lib.types.str;
          description = "The cloudflare zone runner hostnames are under.";
        };
        runners = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          description = "Tailnet machine names allowed to report. Each owns *.<name>.<domain>.";
        };
        tailnet = lib.mkOption {
          type = lib.types.str;
          example = "example.ts.net";
          description = "MagicDNS suffix of the tailnet the runners are on. A machine from any other is refused.";
        };
        port = lib.mkOption {
          type = lib.types.port;
          default = 8377;
          description = "Port to listen on.";
        };
        interface = lib.mkOption {
          type = lib.types.str;
          default = "tailscale0";
          description = "The only interface the port is opened on.";
        };
        environmentFile = lib.mkOption {
          type = lib.types.path;
          description = "File that sets CLOUDFLARE_API_TOKEN, a token that can edit the zone's dns.";
        };
        apiBase = lib.mkOption {
          type = lib.types.str;
          default = "https://api.cloudflare.com/client/v4";
          description = "Cloudflare api to talk to. Tests point this at a fake.";
        };
        tailscale = lib.mkOption {
          type = lib.types.package;
          default = config.services.tailscale.package;
          defaultText = lib.literalExpression "config.services.tailscale.package";
          description = "Provides `tailscale whois`, which says which runner is reporting.";
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.services.kudzu-updater = {
          description = "Kudzu DNS updater";
          wantedBy = [ "multi-user.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          path = [ cfg.tailscale ];
          environment = {
            KUDZU_API_BASE = cfg.apiBase;
            KUDZU_DOMAIN = cfg.domain;
            KUDZU_TAILNET = cfg.tailnet;
            KUDZU_RUNNERS = lib.concatStringsSep " " cfg.runners;
            KUDZU_PORT = toString cfg.port;
          };
          serviceConfig = {
            ExecStart = lib.getExe packages.kudzu-updater;
            EnvironmentFile = cfg.environmentFile;
            Restart = "on-failure";
            RestartSec = 5;
            DynamicUser = true;
            ProtectHome = true;
            PrivateTmp = true;
          };
        };

        networking.firewall.interfaces.${cfg.interface}.allowedTCPPorts = [ cfg.port ];
      };
    };
}
