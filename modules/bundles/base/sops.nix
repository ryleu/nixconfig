# set up encrypted secrets. see ../../../secrets
{ inputs, ... }:
{
  flake.modules.nixos.base =
    { pkgs, ... }:
    {
      imports = [
        inputs.sops-nix.nixosModules.sops
      ];

      # need a host key
      services.openssh.generateHostKeys = true;
      sops = {
        # only decrypt with ssh host key
        age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
        gnupg.sshKeyPaths = [ ];
      };

      environment.systemPackages = [
        pkgs.sops
        pkgs.ssh-to-age
      ];
    };
}
