{
  flake.modules.homeManager.wyleu-keys =
    _:

    {
      # hosts this user connects to. the shared defaults are in ssh-client
      programs.ssh = {
        settings = {
          "gitlab.com" = {
            HostName = "gitlab.com";
            User = "git";
            IdentityFile = "~/.ssh/id_ed25519";
            IdentitiesOnly = true;
          };
        };
      };
    };

  flake.modules.nixos.wyleu-keys = {
    sops.secrets.id_ed25519-key-wyleu = {
      sopsFile = ../../../secrets/wyleu.yaml;
      key = "id_ed25519-key";
      path = "/home/wyleu/.ssh/id_ed25519";
      mode = "0600";
      owner = "wyleu";
      group = "users";
    };
  };
}
