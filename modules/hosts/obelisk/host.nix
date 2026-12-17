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

      # kudzu runners route here, to the homepage and the sites in `expose`
      kudzu-upstream = {
        address = "100.86.13.121";
        expose = [ "amp" ];
        exposeRoot = true;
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
