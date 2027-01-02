{
  # the github key is its own part so a machine can have it without the rest
  requires.ryleu-keys = [ "ryleu-github-key" ];

  flake.modules.homeManager.ryleu-github-key = {
    programs.ssh.settings."github.com" = {
      HostName = "github.com";
      User = "git";
      IdentityFile = "~/.ssh/github";
      IdentitiesOnly = true;
    };
  };

  flake.modules.nixos.ryleu-github-key = {
    sops.secrets.github-key-ryleu = {
      sopsFile = ../../../secrets/obelisk.yaml;
      key = "ryleu-github-key";
      path = "/home/ryleu/.ssh/github";
      mode = "0600";
      owner = "ryleu";
      group = "users";
    };
  };
  flake.modules.homeManager.ryleu-keys =
    _:

    {
      # user-specific ssh config
      programs.ssh = {
        settings = {
          "ripi" = {
            HostName = "ripi";
            User = "ryleu";
            IdentityFile = "~/.ssh/ripi";
            IdentitiesOnly = true;
          };

          "redoak" = {
            HostName = "100.65.152.98";
            User = "willow";
            IdentityFile = "~/.ssh/redoak";
            IdentitiesOnly = false;
          };

          "proxy" = {
            HostName = "proxy";
            User = "ryleu";
            IdentityFile = "~/.ssh/proxy";
            IdentitiesOnly = true;
          };

          "monument.lan" = {
            HostName = "192.168.1.210";
            User = "truenas_admin";
            IdentityFile = "~/.ssh/monument";
            IdentitiesOnly = true;
          };

          "clucky" = {
            HostName = "192.168.1.69";
            User = "clucky";
          };

          "spotipi" = {
            HostName = "spotipi";
            User = "ryleu";
            IdentityFile = "~/.ssh/github";
            IdentitiesOnly = true;
          };
        };
      };
    };

  flake.modules.nixos.ryleu-keys =
    let
      sopsFile = ../../../secrets/ryleu.yaml;
    in
    {
      # user-specific sops config
      sops.secrets = {
        id_ed25519-key-ryleu = {
          inherit sopsFile;
          key = "id_ed25519-key";
          path = "/home/ryleu/.ssh/id_ed25519";
          mode = "0600";
          owner = "ryleu";
          group = "users";
        };
        redoak-key-ryleu = {
          inherit sopsFile;
          key = "redoak-key";
          path = "/home/ryleu/.ssh/redoak";
          mode = "0600";
          owner = "ryleu";
          group = "users";
        };
        monument-key-ryleu = {
          inherit sopsFile;
          key = "monument-key";
          path = "/home/ryleu/.ssh/monument";
          mode = "0600";
          owner = "ryleu";
          group = "users";
        };
        proxy-key-ryleu = {
          inherit sopsFile;
          key = "proxy-key";
          path = "/home/ryleu/.ssh/proxy";
          mode = "0600";
          owner = "ryleu";
          group = "users";
        };
        ripi-key-ryleu = {
          inherit sopsFile;
          key = "ripi-key";
          path = "/home/ryleu/.ssh/ripi";
          mode = "0600";
          owner = "ryleu";
          group = "users";
        };
        cosign-key-ryleu = {
          inherit sopsFile;
          key = "cosign-key";
          path = "/home/ryleu/.cosign/cosign.key";
          mode = "0600";
          owner = "ryleu";
          group = "users";
        };
      };
    };
}
