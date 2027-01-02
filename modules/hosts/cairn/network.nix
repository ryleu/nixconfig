# define network interfaces
{
  hosts.cairn.modules = [
    {
      systemd.network.networks = {
        # the one wired port
        "10-wired-dhcp" = {
          matchConfig.Name = "en* eth*";
          networkConfig = {
            DHCP = "yes";
            IPv6AcceptRA = true;
          };
        };
      };
      systemd.network.wait-online.anyInterface = true;
    }
  ];
}
