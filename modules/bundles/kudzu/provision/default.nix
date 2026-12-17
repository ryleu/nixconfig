# nix run .#kudzu-provision -- <runner> /dev/<card>
{
  perSystem =
    { pkgs, ... }:
    {
      packages.kudzu-provision = pkgs.writeShellApplication {
        name = "kudzu-provision";
        # nix and sudo come from the machine it runs on
        runtimeInputs = with pkgs; [
          util-linux
          parted
          e2fsprogs
          coreutils
          gawk
          gnused
          gnugrep
        ];
        text = builtins.readFile ./provision.sh;
      };
    };
}
