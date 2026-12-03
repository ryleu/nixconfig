# define network interfaces
{
  hosts.obelisk.modules = [
    {
      systemd.network.networks = {
        # match any NIC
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
