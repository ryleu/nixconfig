# a runner joins the tailnet by itself the first time it boots, with a
# single-use key that kudzu-provision left on the card. the key is deleted
# once it has been used
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.kudzu.join;
  packages = import ../packages { inherit pkgs; };
in
{
  options.services.kudzu.join = {
    enable = lib.mkEnableOption "joining the tailnet on first boot";
    keyFile = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/kudzu/tailscale-authkey";
      description = "Where kudzu-provision leaves the single-use key.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.kudzu-join = {
      description = "Join the tailnet with the key the card was provisioned with";
      wantedBy = [ "multi-user.target" ];
      after = [
        "tailscaled.service"
        "network-online.target"
      ];
      wants = [
        "tailscaled.service"
        "network-online.target"
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${lib.getExe packages.kudzu-join} ${cfg.keyFile}";
        # no internet yet, most likely. the key is still there to try again
        Restart = "on-failure";
        RestartSec = 30;
      };
    };
  };
}
