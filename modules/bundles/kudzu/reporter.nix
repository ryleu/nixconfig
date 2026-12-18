# the runner tells the dns updaters which lan address it has, and whether the
# lan's own resolver will hand that address back for the runner's name
#
# a plain nixos module with its own options. the kudzu bundle fills them in
{ config, ... }:
let
  inherit (config.helpers) kudzuLanAddress;
in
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

      report = pkgs.writeShellApplication {
        name = "kudzu-report";
        runtimeInputs = with pkgs; [
          (kudzuLanAddress pkgs)
          jq
          curl
          dig
          systemd
          coreutils
        ];
        text = ''
          runner=${lib.escapeShellArg cfg.runner}
          domain=${lib.escapeShellArg cfg.domain}
          updaters=(${lib.escapeShellArgs cfg.updaters})

          read -r address dev _ < <(kudzu-lan-address) || true
          if [ -z "''${address:-}" ]; then
            echo "no lan address yet"
            exit 0
          fi

          # ask a resolver the lan's dhcp handed out for the runner's own name.
          #   ok       it answers with this address
          #   stale    it answers with another address: dns is behind, or the
          #            record has not been made yet
          #   blocked  it answers with nothing, which is what dns rebinding
          #            protection looks like
          #   unknown  dhcp named no resolver, or none of them answered
          rebind=unknown
          resolvers=$(networkctl status "$dev" --json=short 2>/dev/null \
            | jq -r '.DNS[]? | select(.ConfigSource == "DHCPv4") | .AddressString' || true)
          # whether the lan's dhcp hands out this runner as the dns server
          handed=false
          for resolver in $resolvers; do
            [ "$resolver" != "$address" ] || handed=true
          done

          for resolver in $resolvers; do
            # dig fails when the resolver does not answer. try the next one
            answer=$(dig +short +time=2 +tries=1 A "probe.$runner.$domain" "@$resolver" 2>/dev/null) || continue
            # the last line that is an address. the lines before are cnames
            answer=$(grep -E '^[0-9.]+$' <<<"$answer" | tail -n1 || true)
            case "$answer" in
              "$address") rebind=ok ;;
              "" | 0.0.0.0) rebind=blocked ;;
              *) rebind=stale ;;
            esac
            break
          done

          body=$(jq -nc --arg address "$address" --arg rebind "$rebind" '{address: $address, rebind: $rebind}')
          sent=0
          for updater in "''${updaters[@]}"; do
            if curl -fsS -m 10 -X POST -H 'Content-Type: application/json' -d "$body" "$updater/v1/report"; then
              echo
              sent=1
            fi
          done

          echo "$runner is $address, rebind check: $rebind"

          # for the kudzu.local page. written whole, then moved into place
          status=${lib.escapeShellArg cfg.statusFile}
          jq -nc --arg runner "$runner" --arg address "$address" --arg rebind "$rebind" \
            --argjson reported "$sent" --argjson checked "$(date +%s)" --argjson handed "$handed" \
            '{runner: $runner, address: $address, rebind: $rebind, dns: $handed, reported: ($reported == 1), checked: $checked}' \
            > "$status.new"
          chmod 644 "$status.new"
          mv "$status.new" "$status"
          # not a failure: the runner keeps routing without an updater, and a
          # failed unit here would fail a deploy. the updaters' /v1/status
          # shows when each runner last got through
          [ "$sent" = 1 ] || echo "warning: no updater took the report" >&2
        '';
      };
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
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe report;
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
