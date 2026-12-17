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

  installer = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      (
        { pkgs, modulesPath, ... }:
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
          imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ];

          image.baseName = lib.mkForce "nixconfig-installer-${pkgs.stdenv.hostPlatform.linuxArch}";

          nixpkgs.hostPlatform = "x86_64-linux";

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
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPn/d2gkRPiBxJbFC5PHdusFRH2hA0MpszwLl5xDIppb riley@ryleu.me"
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
        }
      )
    ];
  };
in
{
  flake.nixosConfigurations.installer = installer;
  flake.packages.x86_64-linux.installer = installer.config.system.build.isoImage;
}
