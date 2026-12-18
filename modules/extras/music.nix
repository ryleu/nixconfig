{ inputs, ... }:
{
  flake.modules.homeManager.music =
    { ... }:
    {
      imports = [
        inputs.spicetify-nix.homeManagerModules.spicetify
      ];

      # let stylix theme it
      programs.spicetify.enable = true;
    };
}
