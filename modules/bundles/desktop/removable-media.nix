# setup for removable media
{
  flake.modules.nixos.desktop = {
    # allow mounting usb storage devices as the user
    services.udisks2.enable = true;
  };

  flake.modules.homeManager.desktop = {
    # auto mount devices
    services.udiskie = {
      enable = true;
      automount = true;
      notify = true;
      tray = "never";
    };
  };
}
