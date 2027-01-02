# colours and fonts, through stylix. what only a screen with a desktop on it
# needs is in ../graphical/theme.nix
{
  flake.modules.nixos.base =
    { pkgs, ... }:
    {
      stylix = {
        enable = true;

        base16Scheme = "${pkgs.base16-schemes}/share/themes/gruvbox-dark-hard.yaml";

        polarity = "dark";

        opacity = {
          terminal = 0.85;
          desktop = 0.85;
        };

        fonts = {
          monospace = {
            name = "FiraCode Nerd Font";
            package = pkgs.nerd-fonts.fira-code;
          };
          sansSerif = {
            name = "Noto Sans";
            package = pkgs.noto-fonts;
          };
          serif = {
            name = "Noto Serif";
            package = pkgs.noto-fonts;
          };
          emoji = {
            name = "Noto Color Emoji";
            package = pkgs.noto-fonts-color-emoji;
          };
        };

        cursor = {
          #name = "phinger-cursors-light";
          #package = pkgs.phinger-cursors;
          name = "Bibata-Modern-Ice";
          package = pkgs.bibata-cursors;
          size = 32;
        };

        icons = {
          enable = true;
          package = pkgs.papirus-icon-theme;
          dark = "Papirus-Dark";
          light = "Papirus";
        };
      };
    };
}
