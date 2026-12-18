# every kudzu runner. to add one, add a line and write its card:
#
#   nix run .#kudzu-provision -- runner-02 /dev/<card>
#
# then deploy the servers, which answer for the new runner's names
{ lib, ... }:
let
  runners = {
    # the raspberry pi 4b on the desk. becomes runner-01 when its card is
    # next written
    cairn = {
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
