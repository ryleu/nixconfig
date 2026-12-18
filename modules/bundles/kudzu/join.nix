# a runner joins the tailnet by itself the first time it boots, with a
# single-use key that kudzu-provision left on the card. the key is deleted
# once it has been used
{ inputs, ... }:
{
  flake.modules.nixos.kudzu-runner =
    { lib, pkgs, ... }:
    let
      packages = inputs.self.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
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
          ExecStart = "${lib.getExe packages.kudzu-join} /var/lib/kudzu/tailscale-authkey";
          # no internet yet, most likely. the key is still there to try again
          Restart = "on-failure";
          RestartSec = 30;
        };
      };
    };
}
