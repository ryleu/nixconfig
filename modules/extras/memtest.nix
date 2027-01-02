# memtest86+ in the boot menu, to test the memory of a machine that crashes
# in ways that make no sense
#
#   parts.memtest = { };
#
# hold space while the machine starts and pick it from the menu, or from a
# shell, for the next start only:
#
#   sudo systemctl reboot --boot-loader-entry=memtest86.conf
#
# it tests until someone turns the machine off. a pass that is worth
# anything takes hours
#
# the kernel also tests all of it each time the machine starts, which needs
# nobody at the machine. it takes a few minutes, keeps off whatever fails,
# and says what it found:
#
#   grep EarlyMemtestBad /proc/meminfo
#   journalctl -k -b | grep -i "bad mem"
#
# it is a much weaker test than memtest86+. it finds memory that is broken,
# and mostly misses memory that is only wrong now and then
{
  # it is signed with the secure boot keys and put beside the boot loader
  requires.memtest = [ "uefi" ];

  flake.modules.nixos.memtest =
    { config, pkgs, ... }:
    let
      esp = config.boot.loader.efi.efiSysMountPoint;
      keys = "${config.boot.lanzaboote.pkiBundle}/keys/db";
      image = "${pkgs.memtest86plus}/mt86plus.efi";
    in
    {
      # every pattern the kernel has
      boot.kernelParams = [ "memtest=17" ];

      # lanzaboote has no option for another entry, and it only cleans up
      # EFI/nixos and EFI/Linux, so this puts one next to its own
      systemd.services.memtest86-install = {
        description = "Put memtest86+ in the boot menu";
        wantedBy = [ "multi-user.target" ];
        unitConfig.RequiresMountsFor = esp;
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        path = [ pkgs.sbsigntool ];
        script = ''
          install -d ${esp}/EFI/memtest86 ${esp}/loader/entries

          # secure boot only starts what our own key has signed. a machine
          # that has no key yet is not enforcing it either
          if [ -e ${keys}/db.key ]; then
            sbsign --key ${keys}/db.key --cert ${keys}/db.pem \
              --output ${esp}/EFI/memtest86/memtest.efi.new ${image}
          else
            install -m 0644 ${image} ${esp}/EFI/memtest86/memtest.efi.new
          fi
          mv ${esp}/EFI/memtest86/memtest.efi.new ${esp}/EFI/memtest86/memtest.efi

          cat > ${esp}/loader/entries/memtest86.conf <<EOF
          title Memtest86+
          efi /EFI/memtest86/memtest.efi
          sort-key z-memtest86
          EOF
        '';
      };
    };
}
