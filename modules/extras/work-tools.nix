{
  flake.modules.homeManager.work-tools =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        # utilities
        dbeaver-bin

        # cli
        google-cloud-sdk # provides gcloud cli
        awscli2
        glab
        acli
        liteparse
        nodejs_latest
        biome # nodejs toolchain
        libnotify
      ];
    };
}
