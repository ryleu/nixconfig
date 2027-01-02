{
  flake.modules.nixos.uefi = {
    # firmware updater
    services.fwupd.enable = true;
  };
}
