{
  flake.modules.homeManager.desktop =
    { config, lib, ... }:
    let
      colors = config.lib.stylix.colors;
    in
    {
      # app launcher
      programs.fuzzel = {
        enable = true;
        settings = {
          main = {
            font = lib.mkForce "${config.stylix.fonts.monospace.name}:size=${toString config.stylix.fonts.sizes.popups}";
            prompt = "'run: '";
            icons-enabled = false;
            lines = 15;
            width = 118;
            horizontal-pad = 8;
            # need for 1.5x scale or it doesn't work
            vertical-pad = 7;
            inner-pad = 6;
          };
          border = {
            width = 1;
            radius = 0;
            selection-radius = 0;
          };
          # look like rofi instead of looking like ass
          colors = {
            selection = lib.mkForce "${colors.base06}ff";
            selection-text = lib.mkForce "${colors.base01}ff";
            selection-match = lib.mkForce "${colors.base08}ff";
          };
        };
      };
    };
}
