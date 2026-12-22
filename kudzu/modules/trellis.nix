# a trellis: a machine that serves kudzu sites. caddy with their
# certificates, the dns updater for runners, dns for the tailnet, and the
# dashboard, all filled in from the fleet it is in
#
#   services.kudzu.fleet = <the fleet>;
#   services.kudzu.trellis = {
#     enable = true;
#     environmentFile = <sets CLOUDFLARE_API_TOKEN>;
#     sites.amp.upstream = "localhost:8080";
#   };
#
# a service on the machine says where it listens with `sites`. the fleet says
# which of them the other machines know about, and which runners may reach
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.kudzu.trellis;
  inherit (config.services.kudzu) fleet;
  inherit (fleet)
    domain
    tailnet
    checkName
    dashboardName
    ;
  fleetLib = import ../fleet/lib.nix { inherit lib; } fleet;

  runners = lib.attrNames fleet.runners;
  # this trellis, as the fleet has it
  self =
    fleet.trellises.${cfg.name}
      or (throw "kudzu: the fleet has no trellis called '${cfg.name}', so no runner would route to it");
  # sites that only this trellis knows about
  private = removeAttrs cfg.sites (lib.attrNames self.sites);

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
    fleet.trellises.${trellis}.sites
    // lib.optionalAttrs (trellis == cfg.name) (
      lib.mapAttrs (_: site: {
        inherit (site) description icon;
        exposed = false;
      }) private
    );
in
{
  imports = [
    ./fleet.nix
    ./serve.nix
    ./updater.nix
    ./trellis-dns.nix
  ];

  options.services.kudzu.trellis = {
    enable = lib.mkEnableOption "being a trellis in the fleet";
    name = lib.mkOption {
      type = lib.types.str;
      default = config.networking.hostName;
      defaultText = lib.literalExpression "config.networking.hostName";
      description = "This trellis's name in the fleet.";
    };
    sites = lib.mkOption {
      default = { };
      description = ''
        Services to serve over https, by name. Each is then at
        https://<name>.<domain> for every device on the tailnet. It stays off
        other people's networks unless the fleet lists it for this trellis as
        exposed.
      '';
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            upstream = lib.mkOption {
              type = lib.types.str;
              example = "localhost:8080";
              description = "Where the service listens.";
            };
            description = lib.mkOption {
              type = lib.types.str;
              default = "";
              description = ''
                One line about the service, for the dashboard. Only for a
                site the fleet does not list. The fleet describes the ones
                it does.
              '';
            };
            icon = lib.mkOption {
              type = lib.types.str;
              default = "mdi-web";
              description = "Icon for the dashboard. Only for a site the fleet does not list.";
            };
          };
        }
      );
    };
    email = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Contact address caddy gives the certificate authorities. With one
        set, caddy can fall back to zerossl when let's encrypt is down.
        Without one it only has let's encrypt, and gives up on a name until
        it is restarted if that fails twice.
      '';
    };
    environmentFile = lib.mkOption {
      type = lib.types.path;
      description = ''
        File that sets CLOUDFLARE_API_TOKEN, a token that can edit the
        domain's dns. For the dns updater and caddy's dns challenge. Both
        read it when they start.
      '';
    };
    dashboardPort = lib.mkOption {
      type = lib.types.port;
      default = 8082;
      description = "Local port the dashboard listens on.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions =
      fleetLib.assertions
      ++ [
        {
          assertion = !(cfg.sites ? ${dashboardName});
          message = "kudzu: a site cannot be called '${dashboardName}', which is the dashboard's name";
        }
      ]
      ++ map (name: {
        assertion = cfg.sites ? ${name};
        message = "kudzu: the fleet lists a site called '${name}' on ${cfg.name}, which has no such site";
      }) (lib.attrNames self.sites);

    services.caddy = {
      # the stock build cannot answer a dns challenge
      package = pkgs.caddy.withPlugins {
        plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
        hash = "sha256-QSiwKqKvSxhksWBF4/MlBOpyXba5xOQ2sRwA0R7399E=";
      };
      inherit (cfg) environmentFile;
      email = lib.mkIf (cfg.email != null) cfg.email;
    };

    services.kudzu = {
      serve = {
        enable = true;
        inherit runners domain checkName;
        sites =
          lib.mapAttrs (name: site: {
            inherit (site) upstream;
            exposed = self.sites.${name}.exposed or false;
          }) cfg.sites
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
        inherit (cfg) environmentFile;
        port = self.updaterPort;
      };

      # every site, wherever it is, so the tailnet can be pointed at any one
      # trellis. the dashboard and the check name are on all of them
      trellisDns = {
        enable = true;
        answers =
          lib.mapAttrs' (
            name: at: lib.nameValuePair "${name}.${domain}" (map (site: site.address) at)
          ) fleetLib.sites
          // lib.mapAttrs' (name: _: lib.nameValuePair "${name}.${domain}" [ self.address ]) private
          // {
            "${dashboardName}.${domain}" = [ self.address ];
            "${checkName}.${domain}" = [ self.address ];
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
      }) (lib.attrNames fleet.trellises);
    };

    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
      80
      443
    ];
  };
}
