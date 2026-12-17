# when a server with a homepage serves kudzu boxes, the homepage answers at
# <host>.<box>.<domain> too and lists each exposed site once per box. its
# usual links are tailnet names, which someone on a box's lan cannot open
{ config, lib, ... }:
let
  boxes = lib.attrNames (lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts);
in
{
  flake.modules.nixos.homepage =
    { config, ... }:
    let
      upstream = config.parts.kudzu-upstream or null;
      host = config.networking.hostName;
      inherit (config.parts.caddy) sites tailnet;
    in
    lib.mkIf (upstream != null) {
      parts.homepage.services = lib.listToAttrs (
        lib.concatMap (
          box:
          map (
            name:
            lib.nameValuePair "${name} (${box})" {
              href = "https://${name}.${box}.${upstream.domain}/";
              inherit (sites.${name}) description icon;
              group = "Through ${box}";
            }
          ) upstream.expose
        ) boxes
        ++ lib.optionals upstream.shortNames (
          map (
            name:
            lib.nameValuePair "${name} (kudzu)" {
              href = "https://${name}.${upstream.domain}/";
              inherit (sites.${name}) description icon;
              group = "On a network with a box";
            }
          ) upstream.expose
        )
      );

      # homepage refuses requests for a host it was not told about
      services.homepage-dashboard.allowedHosts = lib.mkIf upstream.exposeRoot (
        lib.mkForce (
          lib.concatStringsSep "," (
            [ "${host}.${tailnet}" ]
            ++ map (box: "${host}.${box}.${upstream.domain}") boxes
            ++ lib.optional upstream.shortNames "${host}.${upstream.domain}"
          )
        )
      );
    };
}
