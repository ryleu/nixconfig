# watch obelisk's disk, and push a notification when it complains.
#
# one old spinning disk and no second copy of the data, so btrfs can say a
# file is damaged but cannot repair it. smartd watches the disk, a monthly
# scrub reads everything back, and a daily check notices when btrfs has
# counted a new error
#
# notifications go to an ntfy topic. the secret is the topic's whole url
# (https://ntfy.sh/<topic>), and anyone who knows it can read and post, so
# subscribe to it on a phone and tell nobody
{
  hosts.obelisk.modules = [
    (
      { config, pkgs, ... }:
      let
        # title in $1, body on stdin
        notify = pkgs.writeShellScript "obelisk-notify" ''
          ${pkgs.curl}/bin/curl --fail --silent --show-error \
            --max-time 30 --retry 3 \
            --header "Title: $1" --header "Priority: high" \
            --data-binary @- \
            "$(${pkgs.coreutils}/bin/cat ${config.sops.secrets.obelisk-ntfy-url.path})" \
            > /dev/null
        '';

        # smartd describes the problem in its environment
        smartdNotify = pkgs.writeShellScript "obelisk-smartd-notify" ''
          echo "$SMARTD_FULLMESSAGE" | ${notify} "obelisk: $SMARTD_FAILTYPE on $SMARTD_DEVICE"
        '';
      in
      {
        sops.secrets.obelisk-ntfy-url = {
          sopsFile = ../../../secrets/obelisk.yaml;
          key = "ntfy-url";
        };

        environment.systemPackages = [ pkgs.smartmontools ];

        services.smartd = {
          enable = true;
          # nobody is logged in to read a wall message, and the module only
          # runs one script. this is the line it would write, with ours
          notifications.wall.enable = false;
          defaults.monitored = "-a -m <nomailer> -M exec ${smartdNotify}";
        };

        services.btrfs.autoScrub = {
          enable = true;
          interval = "monthly";
          fileSystems = [ "/" ];
        };

        # btrfs only counts a bad checksum and logs it. this notices when the
        # counts change, whether a scrub or an ordinary read found the error.
        # they never go back down on their own: `btrfs device stats -z /`
        # clears them
        systemd.services.btrfs-errors = {
          description = "Notify when btrfs counts new errors";
          # an hour after amp's nightly backup, which reads the most
          startAt = "*-*-* 05:00:00";
          serviceConfig = {
            Type = "oneshot";
            StateDirectory = "btrfs-errors";
          };
          script = ''
            stats=$(${pkgs.btrfs-progs}/bin/btrfs device stats /)
            seen=$STATE_DIRECTORY/stats

            if [ "$stats" != "$(cat "$seen" 2> /dev/null)" ]; then
              if echo "$stats" | grep --quiet --invert-match ' 0$'; then
                echo "$stats" | ${notify} "obelisk: btrfs errors"
              fi
              # only once it is sent, so a failed send is tried again
              echo "$stats" > "$seen"
            fi
          '';
        };
      }
    )
  ];
}
