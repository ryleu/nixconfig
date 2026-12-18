# a trellis answers dns for the kudzu names over the tailnet, so a device on
# the tailnet reaches <site>.<domain> with no runner near it. the tailnet has
# to send that domain's questions here: in the tailscale admin console, add
# this machine as a nameserver restricted to the domain (split dns)
#
# a plain nixos module with its own options. kudzu-trellis fills them in
{
  flake.modules.nixos.kudzu-trellis-dns =
    { config, lib, ... }:
    let
      cfg = config.services.kudzu.trellisDns;
    in
    {
      options.services.kudzu.trellisDns = {
        enable = lib.mkEnableOption "answering kudzu names over the tailnet";
        answers = lib.mkOption {
          type = lib.types.attrsOf (lib.types.nonEmptyListOf lib.types.str);
          example = {
            "amp.holymike.com" = [ "100.86.13.121" ];
          };
          description = "Tailnet addresses to answer each name with. Everything else is passed on.";
        };
        interface = lib.mkOption {
          type = lib.types.str;
          default = "tailscale0";
          description = "The only interface to answer on.";
        };
        upstream = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "1.1.1.1"
            "9.9.9.9"
          ];
          description = ''
            Where every other question goes. Not this machine's own resolver:
            that one sends the domain's questions back here.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        services.dnsmasq = {
          enable = true;
          # this machine keeps its own resolver. this one is for the tailnet
          resolveLocalQueries = false;
          settings = {
            inherit (cfg) interface;
            bind-dynamic = true;

            no-hosts = true;
            no-resolv = true;
            server = cfg.upstream;

            address = lib.concatLists (
              lib.mapAttrsToList (name: map (address: "/${name}/${address}")) cfg.answers
            );
            # a name listed here is answered here and nowhere else. left
            # alone, dnsmasq passes on every question about it but the one for
            # an ipv4 address, and the public answer to the rest (ipv6, https
            # records) sends a device to the help page instead
            local = map (name: "/${name}/") (lib.attrNames cfg.answers);

            cache-size = 2000;
          };
        };

        networking.firewall.interfaces.${cfg.interface} = {
          allowedUDPPorts = [ 53 ];
          allowedTCPPorts = [ 53 ];
        };
      };
    };
}
