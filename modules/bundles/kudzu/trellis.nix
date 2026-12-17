# a server that kudzu runners route to. plug it in beside caddy:
#
#   parts.kudzu-trellis = {
#     address = "100.x.y.z";      # this machine on the tailnet
#     expose = [ "amp" ];         # caddy sites to serve through runners
#     shared = [ "amp" ];         # of those, ones other trellises run too
#     exposeRoot = true;          # and the homepage
#   };
#
# every runner then routes <site>.<runner>.<domain> here, and this machine keeps
# the runners' dns records current
flake@{ config, lib, ... }:
let
  runners = lib.attrNames (lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts);
in
{
  requires.kudzu-trellis = [
    "caddy"
    "kudzu-serve"
    "kudzu-updater"
  ];

  settings.kudzu-trellis =
    { lib, ... }:
    {
      options = {
        address = lib.mkOption {
          type = lib.types.str;
          example = "100.86.13.121";
          description = "This machine's tailnet address. Runners route to it by address, not by name.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          default = "holymike.com";
          description = "Domain the runner hostnames are under.";
        };
        expose = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Names of caddy sites to serve through runners. Anyone on a runner's lan
            can reach these, so each needs its own login.
          '';
        };
        shared = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Sites in `expose` that are one service running on several
            trellises. Runners spread connections for a shared site over
            every trellis that exposes it. A site that two trellises expose
            is an error unless both list it here.
          '';
        };
        exposeRoot = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Serve caddy's root (the homepage) at <host>.<runner>.<domain>.";
        };
        shortNames = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            Also serve <site>.<domain>, for networks that use a runner as their
            dns server. Each name gets its own certificate, so it shows up in
            public certificate logs.
          '';
        };
        email = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = ''
            Contact address caddy gives the certificate authorities. With one
            set, caddy can fall back to zerossl when let's encrypt is down.
            Without one it only has let's encrypt, and gives up on a name
            until it is restarted if that fails twice.
          '';
        };
        updaterPort = lib.mkOption {
          type = lib.types.port;
          default = 8377;
          description = "Port the dns updater listens on, on the tailnet.";
        };
      };
    };

  flake.modules.nixos.kudzu-trellis =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (flake.config.helpers) kudzuDeployKey;
      cfg = config.parts.kudzu-trellis;
      inherit (config.parts.caddy) sites;
      token = config.age.secrets.kudzu-cloudflare-env.path;
    in
    {
      assertions =
        map (name: {
          assertion = sites ? ${name};
          message = "kudzu-trellis: expose names '${name}', which is not a caddy site";
        }) cfg.expose
        ++ map (name: {
          assertion = lib.elem name cfg.expose;
          message = "kudzu-trellis: shared names '${name}', which is not in expose";
        }) cfg.shared
        ++ map (message: {
          assertion = false;
          inherit message;
        }) flake.config.helpers.kudzuUnsharedSites;

      # `deploy` comes in as root with the kudzu deploy key, and only over the
      # tailnet. the server bundle lets no one be root otherwise
      users.users.root.openssh.authorizedKeys.keys = [ kudzuDeployKey ];
      services.openssh.settings = {
        PermitRootLogin = lib.mkForce "prohibit-password";
        AllowUsers = [
          "root@100.64.0.0/10"
          "root@fd7a:115c:a1e0::/48"
        ];
      };

      # CLOUDFLARE_API_TOKEN, for the dns updater and caddy's dns challenge
      age.secrets.kudzu-cloudflare-env.file = ../../../secrets/kudzu-cloudflare-env.age;

      services.caddy = {
        # the stock build cannot answer a dns challenge
        package = pkgs.caddy.withPlugins {
          plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
          hash = "sha256-QSiwKqKvSxhksWBF4/MlBOpyXba5xOQ2sRwA0R7399E=";
        };
        environmentFile = token;
        email = lib.mkIf (cfg.email != null) cfg.email;
      };

      # both read the token into their environment when they start, so a new
      # token means nothing to them until they are started again
      systemd.services = {
        caddy.restartTriggers = [ config.age.secrets.kudzu-cloudflare-env.file ];
        kudzu-updater.restartTriggers = [ config.age.secrets.kudzu-cloudflare-env.file ];
      };

      services.kudzu = {
        serve = {
          enable = true;
          inherit runners;
          inherit (cfg) domain;
          root = if cfg.exposeRoot then config.parts.caddy.root else null;
          inherit (cfg) shortNames;
          # let's encrypt first. with a contact address, zerossl when that
          # fails. caddy only tries the second if both are spelled out
          tls =
            let
              challenge = ''
                dns cloudflare {env.CLOUDFLARE_API_TOKEN}
                resolvers 1.1.1.1
              '';
            in
            ''
              issuer acme {
                ${challenge}
              }
            ''
            + lib.optionalString (cfg.email != null) ''
              issuer acme {
                dir https://acme.zerossl.com/v2/DV90
                ${challenge}
              }
            '';
          sites = lib.genAttrs cfg.expose (
            name:
            let
              site = sites.${name};
            in
            {
              inherit (site) upstream;
              # a site caddy serves under /_/<name> and passes on with the
              # prefix still on only works under that path
              redirectTo = if site.port == null && !site.stripPrefix then "/_/${name}/" else null;
            }
          );
        };
        updater = {
          enable = true;
          inherit runners;
          inherit (cfg) domain;
          port = cfg.updaterPort;
          environmentFile = token;
        };
      };
    };
}
