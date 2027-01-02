# define network interfaces
{
  hosts.monument.modules = [
    {
      systemd.network.networks = {
        # match any NIC. the r730 has four, and any one with a cable will do
        "10-wired-dhcp" = {
          matchConfig.Name = "en*";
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
