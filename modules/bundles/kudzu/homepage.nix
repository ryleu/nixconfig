# when a server with a homepage serves kudzu runners, the homepage answers at
# <host>.<runner>.<domain> too and lists each exposed site once per runner. its
# usual links are tailnet names, which someone on a runner's lan cannot open
{ config, lib, ... }:
let
  runners = lib.attrNames (lib.filterAttrs (_: host: host.parts.kudzu != null) config.hosts);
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
          runner:
          map (
            name:
            lib.nameValuePair "${name} (${runner})" {
              href = "https://${name}.${runner}.${upstream.domain}/";
              inherit (sites.${name}) description icon;
              group = "Through ${runner}";
            }
          ) upstream.expose
        ) runners
        ++ lib.optionals upstream.shortNames (
          map (
            name:
            lib.nameValuePair "${name} (kudzu)" {
              href = "https://${name}.${upstream.domain}/";
              inherit (sites.${name}) description icon;
              group = "On a network with a runner";
            }
          ) upstream.expose
        )
      );

      # homepage refuses requests for a host it was not told about
      services.homepage-dashboard.allowedHosts = lib.mkIf upstream.exposeRoot (
        lib.mkForce (
          lib.concatStringsSep "," (
            [ "${host}.${tailnet}" ]
            ++ map (runner: "${host}.${runner}.${upstream.domain}") runners
            ++ lib.optional upstream.shortNames "${host}.${upstream.domain}"
          )
        )
      );
    };
}
