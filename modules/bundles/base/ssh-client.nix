# base config for ssh client. further config is per-user
{ config, lib, ... }:
let
  # our own machines that run sshd (the server bundle)
  servers = lib.attrNames (lib.filterAttrs (_: host: host.parts.server != null) config.hosts);
in
{
  flake.modules.homeManager.base = {
    # use the user-level agent, not the system one
    services.ssh-agent.enable = true;

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      # only use hybrid keys. https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662430/nsa-advises-immediate-transition-to-post-quantum-cryptography-to-protect-nation/
      extraConfig = ''
        PreferredAuthentications publickey,password
        IdentitiesOnly true
        KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com
        IdentityFile ~/.ssh/id_mldsa44_ed25519
      '';
      settings = {
        "*" = {
          AddKeysToAgent = "yes";
          ForwardAgent = true;
          Compression = true;
        };
      }
      # they prove who they are with their ml-dsa host key, and with no other
      // lib.optionalAttrs (servers != [ ]) {
        ${lib.concatStringsSep " " servers}.HostKeyAlgorithms = "ssh-mldsa44-ed25519";
      };
    };
  };
}
