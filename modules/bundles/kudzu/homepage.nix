# when a server with a homepage serves kudzu runners, the homepage answers at
# <host>.<runner>.<domain> too and lists each exposed site once per runner. its
# usual links are tailnet names, which someone on a runner's lan cannot open
{ config, lib, ... }:
let
  runners = lib.attrNames config.helpers.kudzuRunners;
  inherit (config.kudzu) domain;
in
{
  flake.modules.nixos.homepage =
    { config, ... }:
    let
      trellis = config.parts.kudzu-trellis or null;
      host = config.networking.hostName;
      inherit (config.parts.caddy) sites tailnet;
    in
    lib.mkIf (trellis != null) {
      parts.homepage.services = lib.listToAttrs (
        lib.concatMap (
          runner:
          map (
            name:
            lib.nameValuePair "${name} (${runner})" {
              href = "https://${name}.${runner}.${domain}/";
              inherit (sites.${name}) description icon;
              group = "Through ${runner}";
            }
          ) trellis.expose
        ) runners
        ++ lib.optionals trellis.shortNames (
          map (
            name:
            lib.nameValuePair "${name} (kudzu)" {
              href = "https://${name}.${domain}/";
              inherit (sites.${name}) description icon;
              group = "On a network with a runner";
            }
          ) trellis.expose
        )
      );

      # homepage refuses requests for a host it was not told about
      services.homepage-dashboard.allowedHosts = lib.mkIf trellis.exposeRoot (
        lib.mkForce (
          lib.concatStringsSep "," (
            [ "${host}.${tailnet}" ]
            ++ map (runner: "${host}.${runner}.${domain}") runners
            ++ lib.optional trellis.shortNames "${host}.${domain}"
          )
        )
      );
    };
}
