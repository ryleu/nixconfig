# a machine that serves kudzu sites. kudzu's own trellis module, from
# ../../../kudzu, does the work. this plugs it in to a machine here: which
# fleet it is in, and where its cloudflare token is
#
#   parts.kudzu-trellis = { };
#
# a service on the machine says where it listens:
#
#   requires.<part> = [ "kudzu-trellis" ];
#   services.kudzu.trellis.sites.<name>.upstream = "localhost:1234";
#
# it is then at https://<name>.<domain> for every device on the tailnet. it
# stays off other people's networks until ../../../fleet/fleet.nix lists it
# for this machine. that file also has the machine's tailnet address
{ inputs, ... }:
{
  settings.kudzu-trellis =
    { lib, ... }:
    {
      options.email = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Contact address caddy gives the certificate authorities. With one
          set, caddy can fall back to zerossl when let's encrypt is down.
        '';
      };
    };

  flake.modules.nixos.kudzu-trellis =
    { config, ... }:
    let
      token = config.age.secrets.kudzu-cloudflare-env;
    in
    {
      imports = [ inputs.kudzu.nixosModules.trellis ];

      # CLOUDFLARE_API_TOKEN, for the dns updater and caddy's dns challenge
      age.secrets.kudzu-cloudflare-env.file = ../../../secrets/kudzu-cloudflare-env.age;

      services.kudzu = {
        inherit (inputs.fleet) fleet;
        trellis = {
          enable = true;
          inherit (config.parts.kudzu-trellis) email;
          environmentFile = token.path;
        };
      };

      # both read the token into their environment when they start, so a new
      # token means nothing to them until they are started again
      systemd.services = {
        caddy.restartTriggers = [ token.file ];
        kudzu-updater.restartTriggers = [ token.file ];
      };
    };
}
