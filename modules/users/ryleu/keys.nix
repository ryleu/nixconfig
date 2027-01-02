{
  # the github key is its own part so a machine can have it without the rest
  requires.ryleu-keys = [ "ryleu-github-key" ];

  flake.modules.homeManager.ryleu-github-key = {
    programs.ssh.settings."github.com" = {
      HostName = "github.com";
      User = "git";
      IdentityFile = [
        "~/.ssh/github"
        "~/.ssh/old/github"
      ];
      IdentitiesOnly = true;
    };
  };

  flake.modules.nixos.ryleu-github-key =
    let
      mine = key: path: {
        sopsFile = ../../../secrets/obelisk.yaml;
        inherit key path;
        mode = "0600";
        owner = "ryleu";
        group = "users";
      };
    in
    {
      sops.secrets = {
        github-key-ryleu = mine "ryleu-github-key" "/home/ryleu/.ssh/github";
        # TODO: drop once github has the new key
        github-key-old-ryleu = mine "ryleu-github-key-old" "/home/ryleu/.ssh/old/github";
      };
    };
  flake.modules.homeManager.ryleu-keys =
    _:

    {
      # user-specific ssh config
      programs.ssh = {
        settings = {

          "redoak" = {
            HostName = "100.65.152.98";
            User = "willow";
            IdentityFile = [
              "~/.ssh/redoak"
              "~/.ssh/old/redoak"
            ];
            IdentitiesOnly = false;
          };

          "monument.lan" = {
            HostName = "192.168.1.210";
            User = "truenas_admin";
            IdentityFile = [
              "~/.ssh/monument"
              "~/.ssh/old/monument"
            ];
            IdentitiesOnly = true;
          };

          "clucky" = {
            HostName = "192.168.1.69";
            User = "clucky";
          };

          "spotipi" = {
            HostName = "spotipi";
            User = "ryleu";
            IdentityFile = [
              "~/.ssh/github"
              "~/.ssh/old/github"
            ];
            IdentitiesOnly = true;
          };
        };
      };
    };

  flake.modules.nixos.ryleu-keys =
    let
      mine = key: path: {
        sopsFile = ../../../secrets/ryleu.yaml;
        inherit key path;
        mode = "0600";
        owner = "ryleu";
        group = "users";
      };
    in
    {
      # user-specific sops config. the key that logs in to our own machines is
      # ml-dsa with ed25519. the rest are rsa, for hosts that may not know
      # ml-dsa yet
      sops.secrets = {
        id-key-ryleu = mine "id-key" "/home/ryleu/.ssh/id_mldsa44_ed25519";
        redoak-key-ryleu = mine "redoak-key" "/home/ryleu/.ssh/redoak";
        monument-key-ryleu = mine "monument-key" "/home/ryleu/.ssh/monument";
        cosign-key-ryleu = mine "cosign-key" "/home/ryleu/.cosign/cosign.key";

        # TODO: the keys from before the rotation, which anyone who breaks a
        # curve can read out of the old git history. each one goes once its
        # host has the new key and has forgotten this one
        id_ed25519-key-ryleu = mine "id-key-old" "/home/ryleu/.ssh/id_ed25519";
        redoak-key-old-ryleu = mine "redoak-key-old" "/home/ryleu/.ssh/old/redoak";
        monument-key-old-ryleu = mine "monument-key-old" "/home/ryleu/.ssh/old/monument";
      };
    };
}
