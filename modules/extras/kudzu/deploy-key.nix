# the key `deploy` logs in to kudzu machines with, as root, so a deploy asks
# for no password. runners let its public half in because the fleet lists it.
# trellises here let it in below. the private half is a secret that dev
# machines plug in:
#
#   parts.kudzu-deploy-key = { };
#
# every account on such a machine can then `ssh <runner>` and be root there
{ inputs, lib, ... }:
let
  public = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDd9O5jj0DEkA0KN7pRjO6vUpY0T/xpQN37RrtL4bkQ7 kudzu-deploy";
  key = "/run/agenix/kudzu-deploy-key";
  runners = lib.attrNames (inputs.fleet.fleet.runners or { });
in
{
  flake.modules.nixos.kudzu-deploy-key = {
    # owned by root, so ssh does not mind that the whole wheel group can read
    # it, and every account that deploys can use the one copy
    age.secrets.kudzu-deploy-key = {
      file = ../../../secrets/kudzu-deploy-key.age;
      mode = "0440";
      group = "wheel";
    };
  };

  # every runner, by its tailnet name and by its name on a lan. `deploy` goes
  # through ssh, so this is also how it finds the key
  flake.modules.homeManager.kudzu-deploy-key = lib.mkIf (runners != [ ]) {
    programs.ssh.settings.${lib.concatMapStringsSep " " (name: "${name} ${name}.local") runners} = {
      User = "root";
      IdentityFile = key;
      IdentitiesOnly = true;
    };
  };

  # `deploy` comes in to a trellis as root with the same key, and only over
  # the tailnet. the server bundle lets no one be root otherwise
  flake.modules.nixos.kudzu-trellis =
    { lib, ... }:
    {
      users.users.root.openssh.authorizedKeys.keys = [ public ];
      services.openssh.settings = {
        PermitRootLogin = lib.mkForce "prohibit-password";
        AllowUsers = [
          "root@100.64.0.0/10"
          "root@fd7a:115c:a1e0::/48"
        ];
      };
    };
}
