# headless server. formerly rectangle
{
  hosts.obelisk = {
    stateVersion = "26.11";

    parts = {
      base = { };
      uefi = { };
      splash = { };
      server = { };

      session.kind = "none";
      network = {
        stack = "networkd";
        wifi = "none";
      };
      disk.encrypted = true;

      # it crashes like a machine with bad memory
      memtest = { };

      # serves this machine's sites under kudzu names. its tailnet address,
      # and the sites runners may reach, are in fleet/fleet.nix
      kudzu-trellis.email = "riley@ryleu.me";

      amp = {
        lanPorts = [
          {
            from = 25565;
            to = 25600;
          }
        ];
      };
    };

    users.ryleu.parts = {
      ryleu-github-key = { };
    };
  };
}
