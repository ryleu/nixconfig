# the fleet: every runner and trellis on the tailnet, and what they agree on.
# kudzu/fleet/options.nix says what can go here
#
# to add a runner, add it here, deploy the trellises (they answer for the new
# runner's names), and write its card:
#
#   nix run .#kudzu-provision -- runner-02 /dev/<card>
#
# to add a trellis, add it here with its tailnet address, and set
# services.kudzu.fleet to this file in its own configuration. then deploy the
# runners, which route to it
{
  domain = "holymike.com";
  tailnet = "fawn-stonecat.ts.net";

  # one for each person who deploys runners
  deployKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDd9O5jj0DEkA0KN7pRjO6vUpY0T/xpQN37RrtL4bkQ7 kudzu-deploy"
  ];

  trellises = {
    obelisk = {
      address = "100.86.13.121";
      sites.amp = {
        description = "Game server panel";
        icon = "mdi-gamepad-variant";
      };
    };
  };

  runners = {
    # riley's pi 4b @ home
    vine-mountain = {
      board = "rpi4";
      stateVersion = "26.11";
      wifi = true;
      cableAddress = "192.168.7.4/24";
    };
    # wyatt's pi 4b @ home
    vine-valley = {
      board = "rpi4";
      stateVersion = "26.11";
    };
  };
}
