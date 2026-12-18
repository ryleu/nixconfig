# the key `deploy` logs in to kudzu machines with, as root, so a deploy asks
# for no password. runners and trellises let its public half in. the private
# half is a secret that dev machines plug in:
#
#   parts.kudzu-deploy-key = { };
#
# every account on such a machine can then `ssh <runner>` and be root there
{ config, lib, ... }:
let
  runners = lib.attrNames config.helpers.kudzuRunners;
  key = "/run/agenix/kudzu-deploy-key";
in
{
  helpers.kudzuDeployKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDd9O5jj0DEkA0KN7pRjO6vUpY0T/xpQN37RrtL4bkQ7 kudzu-deploy";

  flake.modules.nixos.kudzu-deploy-key = {
    # owned by root, so ssh does not mind that the whole wheel group can read
    # it, and every account that deploys can use the one copy
    age.secrets.kudzu-deploy-key = {
      file = ../../../secrets/kudzu-deploy-key.age;
      mode = "0440";
      group = "wheel";
    };
  };

  # every runner, by its tailnet name and by its name on a lan
  flake.modules.homeManager.kudzu-deploy-key = lib.mkIf (runners != [ ]) {
    programs.ssh.settings.${lib.concatMapStringsSep " " (name: "${name} ${name}.local") runners} = {
      User = "root";
      IdentityFile = key;
      IdentitiesOnly = true;
    };
  };
}
