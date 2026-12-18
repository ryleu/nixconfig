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

      # serves this machine's sites under kudzu names. runners may reach the
      # ones in `expose`
      kudzu-trellis = {
        address = "100.86.13.121";
        expose = [ "amp" ];
        email = "riley@ryleu.me";
      };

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
