{
  inputs,
  config,
  lib,
  ...
}:
let
  # flake source to be copied into the ISO
  src = inputs.self.outPath;

  # revision the source came from
  ref =
    inputs.self.rev or (
      if inputs.self ? dirtyRev then
        # `git checkout` doesn't work with the suffix
        lib.removeSuffix "-dirty" inputs.self.dirtyRev
      else
        "main"
    );

  # only hosts with a disko layout can be installed from the ISO
  hostNames = lib.attrNames (lib.filterAttrs (_: host: host.parts.disk != null) config.hosts);

  # what the installer is, however it gets on to the machine
  common =
    { pkgs, ... }:
    let
      host-install = pkgs.writeShellApplication {
        name = "host-install";
        runtimeInputs = with pkgs; [
          util-linux
          nixos-install-tools
          git
        ];
        # substitute in the hosts, the source and the ref
        text =
          builtins.replaceStrings
            [ "@hosts@" "@src@" "@ref@" ]
            [ (lib.concatStringsSep " " hostNames) src ref ]
            (builtins.readFile ./host-install.sh);
      };
    in
    {
      image.baseName = lib.mkForce "nixconfig-installer-${pkgs.stdenv.hostPlatform.linuxArch}";

      nixpkgs.hostPlatform = "x86_64-linux";

      # a headless machine is installed over its serial port. the same port
      # and speed as modules/hosts/monument/console.nix. the last console
      # named is the one that gets the boot messages from systemd
      boot.kernelParams = [
        "console=tty0"
        "console=ttyS0,115200n8"
      ];

      # useful tools to have on a recovery / reinstall ISO
      environment.systemPackages = with pkgs; [
        host-install
        disko
        git
        gptfdisk
        parted
        pciutils
        sbctl
        tmux
        usbutils
        vim
      ];

      services.openssh.enable = true;
      users.users.root.openssh.authorizedKeys.keys = [
        "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAtZxm2grDLhqrsnawpOyj5Jf5n717v6M7FcXNFUVNgdjp6+FIxJFZ49bxhjXGksuL//svLty0l/Wk19qqdDgfP5eHfoDVItERp8NWV0iP93RlO5lSU0pE+XUMi4cf1X1rI+8R8njGR0ohqWYD8n21czL+LyqUhPTH4BpBiWoj5ZicI+J48sb1Vo8vbselZdPecQZ3OrpHUVVtGZ2+ovySKdKMyCwkD90BCgMige0/dJCy3A77EhS/fvgZwU62mmOkbRtbidyXg9ryzry85ehttX30i3gq7Rp/z8JUHPaRRRgLstvO/gSZubUujnnNo5nyM/z44TmXwHBPxe6CwamvnDd1e3Vx4pDmWzmCq75vKYYqe3yA7+uH3TNaxrywd6uiGepS5igEHcTPSEnNUiImllmaXOZtRQSmhB0ZIfA/21vI95gK1juvpjnaNQdJaKV76CfmXgnknyWKdB7knpgxzrAVhA7CNBTllGtUEbJ1iCn3Z8TCFknIKKZ0gJWBpiE8lllivVC13vHVvWxq9Rot8K69NjfWZmwx+lNqK1P3p0RUGCjcTrVhwwEYBnKvj7VpT7hbL4u5t2yttoXnKaRZmv15C1BkqC72XkT37WLv6e05DWpEgUt3UyWDNbP5hL2sQW9NwIxa7YmCVtbm75UEFLtwjMvVK6lECDaukvqzAjK0w4bofyWs0QAptwrJTWD6yT9vFlyhx/iKu/U58EVzWcEpZfuO+FL7/VtT5k89E7R96xr3z3JEbEFABOEyK4bEuVlJD+txP3knN053WI9MO/qF4yRFdwY1xHpGdIpG8GvxialbNgN9myILV2h/rIB5HuMOuBGc8lcDaUgweVoOL6ytyAQpMVp0sv8kSYsEwI/qCSTVAbYkxPl18hEtLEmgNaodG7ilm/1Jg6mttPwNSe0YQeLgDNmJR7NwY92jmehj6RuAWKIj92HJJzkOQen9AE49zfAtwCfIhWVbAkEEGu87zkHkfKX/bNLbL+7NOAZxnNpxZLnOh0WL6uA3/+OSz96caauREqYJ2tkT7VLEC648jKdbiiqk1qljwZkVr/dD0WjOve1Bup/Pr5dqfiK9Q8SNyVrMZc5Yo9GETv+zjHjascHmLxv5kTrzUFH4ffsIX+FuqqYS29G9zZ5gFa0Stx3WavMKII8mxLzRPKvaUjRbs/7qqfcgJ5DQL7hIw2RxidFnIiFON+fSCyPdysir/9lV49lo7bzhfUSw5RaqAe64kKnMlo07RM2bjiLXrwE33/eOTyud/8sQ6uOqW1zSTa26jAKQCmAauqjymxidp0Cyq3MpAo9F0r7pT8HHogPeYPR5PQlkFBgQaTQOnvwnIGxgs3GmooP5WGI9dCvYa9jP42IroU+JxV/BW6c2NAAPJhS4VOM/XBDwxNTrV0T4qX6GwsiAkD4fmjt9GYNvYWPfX6TkCdVJwSBzOJABuUzqvDnv00nWHdZUI5uKQj5f2wJQuce0pdnp0UGJI/I9doYIioRHKd4Y7ZbBlz061Z1jfHiVYD+nIiZLMv20ToUsAIMzwNhsue4oAy0HTLXYxzLV8qZl42sfFNjY8P9hy7Dsebx3c/XZJNv9f8n1Npn12GPPuEr+KHf/hAOAHj+lD7pS/dGT8LeAU+Xo/Rp+mo5aYGXb7VKu84P90Fnhz/Odso5Fd4Rfz740ABmCWxh0iA/UUdX7i+HE9zbCQt+uKCAC0an7EYRtrHwfpvE1Y4Hpy/UTmljoKZEtbq69X+tzk/UEXR4dDmjTGqI4QpbhVKdBs7qDEgCii7pId7H32XFu ryleu"
      ];

      # `nixos-install` builds the system on the machine running this ISO,
      # so it gets the same nix settings as the base bundle
      nix.settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        trusted-users = [
          "root"
          "nixos"
        ];

        connect-timeout = 5;
        fallback = true;
        substituters = [ "https://cache.ryleu.me/astra" ];
        trusted-public-keys = [ "astra:d9bYlP7iR2odaZA2hYYuZRfaeN89lK+W1hiw6THibeQ=" ];
      };

      services.getty.helpLine = lib.mkForce ''
        The "nixos" and "root" accounts have empty passwords.

        To log in over ssh as "root", use ryleu's key (already installed).

        To provision this machine, run `host-install`.
      '';
    };

  # one installer, two ways to boot it
  build =
    profile:
    inputs.nixpkgs.lib.nixosSystem {
      modules = [
        common
        ({ modulesPath, ... }: { imports = [ (modulesPath + "/installer/${profile}") ]; })
      ];
    };

  # from a usb drive
  installer = build "cd-dvd/installation-cd-minimal.nix";
  # over the network, all in memory. the lights-out bundle serves it
  netboot = build "netboot/netboot-minimal.nix";
in
{
  flake.nixosConfigurations = {
    inherit installer;
    installer-netboot = netboot;
  };

  flake.packages.x86_64-linux = {
    installer = installer.config.system.build.isoImage;

    # what a machine fetches to boot the installer, under the names the ipxe
    # script asks for
    installer-netboot =
      let
        inherit (netboot.config.system) build;
        inherit (netboot.config.system.boot.loader) kernelFile;
      in
      netboot.pkgs.linkFarm "nixconfig-installer-netboot" {
        ${kernelFile} = "${build.kernel}/${kernelFile}";
        initrd = "${build.netbootRamdisk}/initrd";
        "netboot.ipxe" = "${build.netbootIpxeScript}/netboot.ipxe";
      };
  };
}
