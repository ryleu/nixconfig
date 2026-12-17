# a kudzu box: a small headless machine that sits on someone else's LAN and
# on the tailnet. it does not plug in `base`, which assumes EFI, secure boot,
# a disko layout and a themed desktop
{
  flake.modules.nixos.kudzu = {
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      # lets a dev machine push builds to the box
      trusted-users = [
        "root"
        "@wheel"
      ];

      connect-timeout = 5;
      fallback = true;
    };

    # accounts come from the flake only
    users.mutableUsers = false;
    # the user parts set zsh as the login shell
    programs.zsh.enable = true;

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
    };

    # nobody reads the manual on the box
    documentation.enable = false;

    zramSwap.enable = true;
  };
}
