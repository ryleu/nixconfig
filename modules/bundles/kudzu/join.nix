# a runner joins the tailnet by itself the first time it boots, with a
# single-use key that kudzu-provision left on the card. the key is deleted
# once it has been used
{
  flake.modules.nixos.kudzu =
    { config, pkgs, ... }:
    let
      key = "/var/lib/kudzu/tailscale-authkey";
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
        path = [
          config.services.tailscale.package
          pkgs.jq
          pkgs.coreutils
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # no internet yet, most likely. the key is still there to try again
          Restart = "on-failure";
          RestartSec = 30;
        };
        script = ''
          # tailscaled takes a moment to say where it stands
          state=
          for _ in $(seq 30); do
            state=$(tailscale status --json 2>/dev/null | jq -r '.BackendState // empty' || true)
            [ -z "$state" ] || [ "$state" = NoState ] || break
            sleep 1
          done

          if [ "$state" = Running ]; then
            rm -f ${key}
            exit 0
          fi
          if [ ! -s ${key} ]; then
            echo "not on the tailnet, and there is no key on the card. provision it again, or log in by hand with: tailscale up"
            exit 0
          fi

          tailscale up --timeout 60s --auth-key "file:${key}"
          rm -f ${key}
          echo "joined the tailnet"
        '';
      };
    };
}
