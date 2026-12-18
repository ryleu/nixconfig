# a kudzu runner: a small headless machine that sits on someone else's LAN and
# on the tailnet. it does not plug in `base`, which assumes EFI, secure boot,
# a disko layout and a themed desktop
{
  flake.modules.nixos.kudzu-runner = {
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      connect-timeout = 5;
      fallback = true;

      # flush what a deploy copies in to the card as it goes, so a power cut
      # part way through does not leave empty files in the store
      fsync-store-paths = true;
    };

    # accounts come from the flake only, and there is one besides root: kudzu,
    # for looking around on a runner. it has no password and cannot become
    # root. root is `deploy`'s, with its own key
    users.mutableUsers = false;
    users.users.kudzu = {
      isNormalUser = true;
      description = "Kudzu";
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPn/d2gkRPiBxJbFC5PHdusFRH2hA0MpszwLl5xDIppb riley@ryleu.me"
      ];
    };

    # nobody reads the manual on the runner
    documentation.enable = false;

    zramSwap.enable = true;
  };
}
