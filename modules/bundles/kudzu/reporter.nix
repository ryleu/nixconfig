# the runner tells the dns updaters which lan address it has, and whether the
# lan's own resolver will hand that address back for the runner's name
#
# the program is the kudzu-report package
#
# a plain nixos module with its own options. kudzu-runner fills them in
{ inputs, ... }:
{
  flake.modules.nixos.kudzu-reporter =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.kudzu.reporter;
      packages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      options.services.kudzu.reporter = {
        enable = lib.mkEnableOption "reporting the runner's lan address";
        runner = lib.mkOption {
          type = lib.types.str;
          default = config.networking.hostName;
          description = "This runner's name, as it appears in its hostnames.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          description = "Domain the runner's hostnames are under.";
        };
        updaters = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          example = [ "http://100.86.13.121:8377" ];
          description = "Every dns updater. A report counts when any one takes it.";
        };
        statusFile = lib.mkOption {
          type = lib.types.path;
          default = "/run/kudzu/status.json";
          description = "Where to leave the result of each report, for the kudzu.local page.";
        };
        interval = lib.mkOption {
          type = lib.types.str;
          default = "1min";
          description = "How often to report.";
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.services.kudzu-report = {
          description = "Report this runner's lan address";
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          environment = {
            KUDZU_RUNNER = cfg.runner;
            KUDZU_DOMAIN = cfg.domain;
            KUDZU_UPDATERS = lib.concatStringsSep " " cfg.updaters;
            KUDZU_STATUS_FILE = cfg.statusFile;
          };
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe packages.kudzu-report;
          };
        };

        systemd.tmpfiles.rules = [ "d ${dirOf cfg.statusFile} 0755 root root -" ];

        systemd.timers.kudzu-report = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnBootSec = "20s";
            OnUnitActiveSec = cfg.interval;
            AccuracySec = "5s";
          };
        };
      };
    };
}
