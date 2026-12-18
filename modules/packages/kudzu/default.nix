# kudzu's own programs. the modules in modules/bundles/kudzu run most of them,
# and two are run by hand:
#
#   nix run .#kudzu-provision -- <runner> /dev/<card>
#   nix run .#kudzu-help-deploy
{
  perSystem =
    { pkgs, lib, ... }:
    let
      # ./<file>.sh as kudzu-<file>, linted, with what it calls on its path
      script =
        file: runtimeInputs:
        pkgs.writeShellApplication {
          name = "kudzu-${file}";
          inherit runtimeInputs;
          text = builtins.readFile (./. + "/${file}.sh");
        };

      lan-address = script "lan-address" [
        pkgs.iproute2
        pkgs.jq
      ];
    in
    {
      packages = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        kudzu-lan-address = lan-address;

        # on a runner
        kudzu-report = script "report" [
          lan-address
          pkgs.coreutils
          pkgs.curl
          pkgs.dig
          pkgs.gnugrep
          pkgs.jq
          pkgs.systemd
        ];
        kudzu-publish = script "publish" [
          lan-address
          pkgs.avahi
          pkgs.coreutils
        ];
        kudzu-certificate = script "certificate" [
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.openssl
        ];
        kudzu-dns-track = script "dns-track" [
          lan-address
          pkgs.coreutils
          pkgs.systemd
        ];
        kudzu-join = script "join" [
          pkgs.coreutils
          pkgs.jq
          pkgs.tailscale
        ];
        # the kudzu.local page: index.html, page.css, page.js
        kudzu-portal = pkgs.runCommandLocal "kudzu-portal" { } "cp -r ${./portal} $out";

        # on a trellis. finds `tailscale` on its path
        kudzu-updater = pkgs.writers.writePython3Bin "kudzu-updater" {
          # long lines, and where a line breaks around an operator
          flakeIgnore = [
            "E501"
            "W503"
          ];
        } (builtins.readFile ./updater.py);

        # by hand, on a dev machine. nix and sudo come from that machine
        kudzu-provision = script "provision" [
          pkgs.coreutils
          pkgs.e2fsprogs
          pkgs.gawk
          pkgs.gnugrep
          pkgs.gnused
          pkgs.parted
          pkgs.util-linux
        ];
        kudzu-help-deploy = pkgs.writeShellApplication {
          name = "kudzu-help-deploy";
          runtimeInputs = [
            pkgs.coreutils
            pkgs.curl
            pkgs.jq
          ];
          text = ''
            export KUDZU_HELP_WORKER=${./help/worker.js}
          ''
          + builtins.readFile ./help/deploy.sh;
        };
      };
    };
}
