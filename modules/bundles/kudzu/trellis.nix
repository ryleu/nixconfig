# a machine that serves kudzu sites: caddy with their certificates, the dns
# updater for runners, dns for the tailnet, and the dashboard. plug it in on a
# server:
#
#   parts.kudzu-trellis = {
#     address = "100.x.y.z";      # this machine on the tailnet
#     expose = [ "amp" ];         # sites that runners may reach
#     shared = [ "amp" ];         # sites that other trellises have too
#   };
#
# services on the machine register with parts.kudzu.sites
flake@{ config, lib, ... }:
let
  inherit (config.kudzu)
    domain
    tailnet
    checkName
    dashboardName
    ;
  runners = lib.attrNames config.helpers.kudzuRunners;
in
{
  requires.kudzu-trellis = [
    "kudzu"
    "kudzu-serve"
    "kudzu-updater"
    "kudzu-trellis-dns"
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
        expose = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Sites that runners may reach. A site not listed here is only for
            the tailnet. Anyone on a runner's lan can reach an exposed site,
            so it needs its own login.
          '';
        };
        shared = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Sites that are one service running on several trellises.
            Connections for a shared site are spread over every trellis that
            has it. A site on two trellises is an error unless both list it
            here.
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
        dashboardPort = lib.mkOption {
          type = lib.types.port;
          default = 8082;
          description = "Local port the dashboard listens on.";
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
      inherit (flake.config.helpers) kudzuDeployKey kudzuSites kudzuUnsharedSites;
      cfg = config.parts.kudzu-trellis;
      inherit (config.parts.kudzu) sites;
      token = config.age.secrets.kudzu-cloudflare-env.path;

      known =
        list: what:
        map (name: {
          assertion = sites ? ${name};
          message = "kudzu-trellis: ${what} names '${name}', which is not a site on this machine";
        }) list;

      # the dashboard: every site on every trellis, under its trellis
      entry = name: site: {
        ${name} = {
          href = "https://${name}.${domain}/";
          inherit (site) icon;
          description = site.description + lib.optionalString (!site.exposed) " (tailnet only)";
        };
      };
      on =
        trellis:
        lib.filterAttrs (_: site: site != null) (
          lib.mapAttrs (_: at: lib.findFirst (site: site.trellis == trellis) null at) kudzuSites
        );
    in
    {
      assertions =
        known cfg.expose "expose"
        ++ known cfg.shared "shared"
        ++ [
          {
            assertion = !(sites ? ${dashboardName});
            message = "kudzu-trellis: a site cannot be called '${dashboardName}', which is the dashboard's name";
          }
        ]
        ++ map (message: {
          assertion = false;
          inherit message;
        }) kudzuUnsharedSites;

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
          inherit runners domain checkName;
          sites =
            lib.mapAttrs (name: site: {
              inherit (site) upstream;
              exposed = lib.elem name cfg.expose;
            }) sites
            // {
              ${dashboardName}.upstream = "localhost:${toString cfg.dashboardPort}";
            };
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
        };

        updater = {
          enable = true;
          inherit runners domain tailnet;
          port = cfg.updaterPort;
          environmentFile = token;
        };

        # every site, wherever it is, so the tailnet can be pointed at any one
        # trellis. the dashboard and the check name are on all of them
        trellisDns = {
          enable = true;
          answers =
            lib.mapAttrs' (
              name: at: lib.nameValuePair "${name}.${domain}" (map (site: site.address) at)
            ) kudzuSites
            // {
              "${dashboardName}.${domain}" = [ cfg.address ];
              "${checkName}.${domain}" = [ cfg.address ];
            };
        };
      };

      services.homepage-dashboard = {
        enable = true;
        listenPort = cfg.dashboardPort;
        allowedHosts = "${dashboardName}.${domain}";
        settings.title = "Project Kudzu";
        # the heading on the page. the title only names the browser tab
        widgets = [
          {
            greeting = {
              text_size = "xl";
              text = "Project Kudzu";
            };
          }
        ];
        services = map (trellis: {
          ${trellis} = lib.mapAttrsToList entry (on trellis);
        }) (lib.attrNames flake.config.helpers.kudzuTrellises);
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
        80
        443
      ];
    };
}
