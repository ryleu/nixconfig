# setup for removable media
{
  flake.modules.nixos.desktop = {
    # allow mounting usb storage devices as the user
    services.udisks2.enable = true;
  };

  flake.modules.homeManager.desktop = {
    # notify about devices, but leave mounting to me
    services.udiskie = {
      enable = true;
      automount = false;
      notify = true;
      tray = "never";
    };
  };
}
