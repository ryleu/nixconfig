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

    # accounts come from the flake only, and there are none to log in with
    # but root, which takes `deploy`'s key and nothing else
    users.mutableUsers = false;

    # nobody reads the manual on the runner
    documentation.enable = false;

    zramSwap.enable = true;
  };
}
