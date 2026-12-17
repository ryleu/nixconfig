# a server that kudzu boxes route to. plug it in beside caddy:
#
#   parts.kudzu-upstream = {
#     address = "100.x.y.z";      # this machine on the tailnet
#     expose = [ "amp" ];         # caddy sites to serve through boxes
#     exposeRoot = true;          # and the homepage
#   };
#
# every box then routes <site>.<box>.<domain> here, and this machine keeps
# the boxes' dns records current
{ config, lib, ... }:
let
  boxes = lib.attrNames (lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts);
in
{
  requires.kudzu-upstream = [
    "caddy"
    "kudzu-serve"
    "kudzu-updater"
  ];

  settings.kudzu-upstream =
    { lib, ... }:
    {
      options = {
        address = lib.mkOption {
          type = lib.types.str;
          example = "100.86.13.121";
          description = "This machine's tailnet address. Boxes route to it by address, not by name.";
        };
        domain = lib.mkOption {
          type = lib.types.str;
          default = "holymike.com";
          description = "Domain the box hostnames are under.";
        };
        expose = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Names of caddy sites to serve through boxes. Anyone on a box's lan
            can reach these, so each needs its own login.
          '';
        };
        exposeRoot = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Serve caddy's root (the homepage) at <host>.<box>.<domain>.";
        };
        shortNames = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = ''
            Also serve <site>.<domain>, for networks that use a box as their
            dns server. Each name gets its own certificate, so it shows up in
            public certificate logs.
          '';
        };
        updaterPort = lib.mkOption {
          type = lib.types.port;
          default = 8377;
          description = "Port the dns updater listens on, on the tailnet.";
        };
      };
    };

  flake.modules.nixos.kudzu-upstream =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.parts.kudzu-upstream;
      inherit (config.parts.caddy) sites;
      token = config.age.secrets.kudzu-cloudflare-env.path;
    in
    {
      assertions = map (name: {
        assertion = sites ? ${name};
        message = "kudzu-upstream: expose names '${name}', which is not a caddy site";
      }) cfg.expose;

      # CLOUDFLARE_API_TOKEN, for the dns updater and caddy's dns challenge
      age.secrets.kudzu-cloudflare-env.file = ../../../secrets/kudzu-cloudflare-env.age;

      services.caddy = {
        # the stock build cannot answer a dns challenge
        package = pkgs.caddy.withPlugins {
          plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
          hash = "sha256-QSiwKqKvSxhksWBF4/MlBOpyXba5xOQ2sRwA0R7399E=";
        };
        environmentFile = token;
      };

      services.kudzu = {
        serve = {
          enable = true;
          inherit boxes;
          inherit (cfg) domain;
          root = if cfg.exposeRoot then config.parts.caddy.root else null;
          inherit (cfg) shortNames;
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
          inherit boxes;
          inherit (cfg) domain;
          port = cfg.updaterPort;
          environmentFile = token;
        };
      };
    };
}
