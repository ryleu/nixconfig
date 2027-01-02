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
            IdentityFile = [
              "~/.ssh/id_mldsa44_ed25519"
              "~/.ssh/id_ed25519"
            ];
            IdentitiesOnly = true;
          };
        };
      };
    };

  flake.modules.nixos.wyleu-keys =
    let
      mine = key: path: {
        sopsFile = ../../../secrets/wyleu.yaml;
        inherit key path;
        mode = "0600";
        owner = "wyleu";
        group = "users";
      };
    in
    {
      sops.secrets = {
        id-key-wyleu = mine "id-key" "/home/wyleu/.ssh/id_mldsa44_ed25519";
        # TODO: drop once gitlab has the new key
        id_ed25519-key-wyleu = mine "id-key-old" "/home/wyleu/.ssh/id_ed25519";
      };
    };
}
