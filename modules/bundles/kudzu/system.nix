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
      # lets a dev machine push builds to the runner
      trusted-users = [
        "root"
        "@wheel"
      ];

      connect-timeout = 5;
      fallback = true;

      # flush what a deploy copies in to the card as it goes, so a power cut
      # part way through does not leave empty files in the store
      fsync-store-paths = true;
    };

    # accounts come from the flake only
    users.mutableUsers = false;
    # the user parts set zsh as the login shell
    programs.zsh.enable = true;

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
    };

    # nobody reads the manual on the runner
    documentation.enable = false;

    zramSwap.enable = true;
  };
}
