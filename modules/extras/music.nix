{ inputs, ... }:
{
  flake.modules.nixos.music = _: {
    systemd.tmpfiles.rules = [
      "d  /srv/music 2775 root users - -"
      "A+ /srv/music -    -    -     - group:users:rwx,default:group:users:rwx"
    ];
    boot.blacklistedKernelModules = [ "apple_mfi_fastcharge" ];
    # innioasis Y1 flashing mode
    services.udev.extraRules = ''
      SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", ATTR{idProduct}=="0003", MODE="0660", GROUP="dialout", TAG+="uaccess", ENV{MTP_NO_PROBE}="1", ENV{BRLTTY_DEVICE_IGNORE}="1"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", ATTR{idProduct}=="2000", MODE="0660", GROUP="dialout", TAG+="uaccess", ENV{MTP_NO_PROBE}="1", ENV{ID_MM_DEVICE_IGNORE}="1", ENV{ID_MM_PORT_IGNORE}="1"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="0e8d", MODE="0660", GROUP="dialout", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1", ENV{ID_MM_PORT_IGNORE}="1"
    '';
  };
  flake.modules.homeManager.music =
    { pkgs, ... }:
    let
      sustain =
        {
          lib,
          rustPlatform,
          fetchFromGitHub,
          gettext,
          pkg-config,
          wrapGAppsHook4,
          gst_all_1,
          gtk4,
          libdiscid,
          librsvg,
          sqlite,
          yt-dlp,
        }:

        rustPlatform.buildRustPackage (finalAttrs: {
          pname = "sustain";
          version = "0.11.0-beta.17";

          src = fetchFromGitHub {
            owner = "open-sustain";
            repo = "sustain";
            tag = "v${finalAttrs.version}";
            hash = "sha256-7qkAO6Brya6qY0lFCFemlCB3SmWBsN/y/vuBmBrP+70=";
          };

          cargoHash = "sha256-QGGF5oAicF/LcRV/BJ+W5vZUaR9wNq4KlHdk5fmAE0o=";

          strictDeps = true;

          nativeBuildInputs = [
            gettext # msgfmt, for `xtask i18n-compile`
            pkg-config
            rustPlatform.bindgenHook # discid-sys
            wrapGAppsHook4
          ];

          buildInputs = [
            gst_all_1.gst-plugins-bad
            gst_all_1.gst-plugins-base
            gst_all_1.gst-plugins-good
            gst_all_1.gstreamer
            gtk4
            libdiscid
            librsvg # SVG loader for the symbolic icons
            sqlite
          ];

          # lang files
          env.SUSTAIN_INSTALLED_LOCALE_DIR = "${placeholder "out"}/share/locale";

          cargoBuildFlags = [
            "--package"
            "sustain-app"
          ];

          postBuild = ''
            cargo run --offline --release --package xtask -- i18n-compile
          '';

          # tests require a display server
          doCheck = false;

          postInstall = ''
            install -Dm644 -t $out/share/applications \
              target/i18n/dist/io.github.open_sustain.sustain.desktop
            install -Dm644 -t $out/share/metainfo \
              target/i18n/dist/io.github.open_sustain.sustain.metainfo.xml
            cp -r target/i18n/dist/locale $out/share/locale
            cp -r data/icons $out/share/icons
          '';

          # youtube imports use yt-dlp
          preFixup = ''
            gappsWrapperArgs+=(
              --suffix PATH : ${lib.makeBinPath [ yt-dlp ]}
            )
          '';

          meta = {
            description = "Music library and player in the lineage of 2010s iTunes";
            homepage = "https://github.com/open-sustain/sustain";
            changelog = "https://github.com/open-sustain/sustain/releases/tag/${finalAttrs.src.tag}";
            license = lib.licenses.gpl3Plus;
            # maintainers = with lib.maintainers; [ ];
            mainProgram = "sustain";
            platforms = lib.platforms.linux;
          };
        });

    in
    {
      imports = [
        inputs.spicetify-nix.homeManagerModules.spicetify
      ];

      # let stylix theme it
      programs.spicetify.enable = true;

      home.packages = [
        (pkgs.callPackage sustain { })
      ];
    };
}
