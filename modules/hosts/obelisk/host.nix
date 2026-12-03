# headless server. formerly rectangle
{
  hosts.obelisk = {
    stateVersion = "26.11";

    parts = {
      base = { };
      server = { };

      session.kind = "none";
      network = {
        stack = "networkd";
        wifi = "none";
      };
      disk.encrypted = true;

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
