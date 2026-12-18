# every kudzu runner. to add one, add a line, deploy the trellises (they
# answer for the new runner's names), and write its card:
#
#   nix run .#kudzu-provision -- runner-02 /dev/<card>
#
# `board` is one of the files in modules/bundles/kudzu/boards: rpi4 or
# opi-zero3
{ lib, ... }:
let
  runners = {
    # the raspberry pi 4b on the desk
    runner-01 = {
      board = "rpi4";
      dev.cableAddress = "192.168.7.4/24";
      wifi = true;
    };
  };

  host = runner: {
    stateVersion = "26.11";

    parts = {
      kudzu-runner = { };
      "kudzu-board-${runner.board}" = { };
    }
    // lib.optionalAttrs (runner ? dev) { kudzu-dev = runner.dev; }
    // lib.optionalAttrs (runner.wifi or false) { kudzu-wifi = { }; };

    users = {
      ryleu.parts = { };
    }
    # the work account, with the key it uses on stela. its part has none
    // lib.optionalAttrs (runner ? dev) { wyleu.parts = { }; };

    modules = lib.optional (runner ? dev) {
      users.users.wyleu.openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID3ETWWGQPgH2cNSFvdyo6/kA9Xni/cebIEz8mXqqzYD riley.mclain@watts.ai"
      ];
    };
  };
in
{
  hosts = lib.mapAttrs (_: host) runners;
}
