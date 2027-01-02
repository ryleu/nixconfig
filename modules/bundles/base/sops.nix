# set up encrypted secrets. ../../../secrets has a yaml file for each set of
# readers, and ../../../.sops.yaml says who those are
{ inputs, ... }:
{
  flake.modules.nixos.base =
    { pkgs, ... }:
    {
      imports = [
        inputs.sops-nix.nixosModules.sops
      ];

      sops = {
        # a machine decrypts with a post-quantum age key of its own, and not
        # with its ssh host key, which is only a curve. a new machine needs one
        # before its first build, and its public half in .sops.yaml:
        #
        #   sudo mkdir -p /var/lib/sops-nix
        #   sudo age-keygen -pq -o /var/lib/sops-nix/key.txt
        age = {
          keyFile = "/var/lib/sops-nix/key.txt";
          sshKeyPaths = [ ];
        };
        gnupg.sshKeyPaths = [ ];
      };

      environment.systemPackages = [
        pkgs.sops
        pkgs.age
      ];
    };
}
