# headless server in the basement. a dell poweredge r730
{
  hosts.monument = {
    stateVersion = "26.11";

    parts = {
      base = { };
      uefi = { };
      server = { };

      session.kind = "none";
      network = {
        stack = "networkd";
        wifi = "none";
      };
      # no tpm module, and it has to come back up on its own after a power cut
      disk.encrypted = false;

      # serves this machine's sites under kudzu names
      kudzu-trellis.email = "riley@ryleu.me";
    };

    users.ryleu.parts = { };
  };
}
