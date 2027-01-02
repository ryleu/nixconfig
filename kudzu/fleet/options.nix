# a fleet: the vines and crowns that work together, and what they all
# have to agree on. every machine in it is handed the same one, as
# services.kudzu.fleet
#
# it holds no secrets, so the people who share a tailnet can share it
{ lib, ... }:
let
  t = lib.types;
  boards = lib.attrNames (import ../boards);

  site.options = {
    description = lib.mkOption {
      type = t.str;
      default = "";
      description = "One line about the service, for the dashboard and the kudzu.local page.";
    };
    icon = lib.mkOption {
      type = t.str;
      default = "mdi-web";
      description = "Icon for the dashboard.";
    };
    exposed = lib.mkOption {
      type = t.bool;
      default = true;
      description = ''
        Whether vines may reach the site. Anyone on a vine's lan can
        reach an exposed site, so it needs its own login. A site that is not
        exposed is only for the tailnet.
      '';
    };
    shared = lib.mkOption {
      type = t.bool;
      default = false;
      description = ''
        Whether this is one service running on several crowns.
        Connections for a shared site are spread over every crown that has
        it. A site on two crowns is an error unless both say so.
      '';
    };
  };

  crown.options = {
    address = lib.mkOption {
      type = t.str;
      example = "100.86.13.121";
      description = "The crown's tailnet address. Vines route to it by address, not by name.";
    };
    updaterPort = lib.mkOption {
      type = t.port;
      default = 8377;
      description = "Port its dns updater listens on, on the tailnet.";
    };
    sites = lib.mkOption {
      type = t.attrsOf (t.submodule site);
      default = { };
      description = ''
        The sites on this crown that the rest of the fleet knows about. The
        crown itself says where each one listens. A site it has that is not
        listed here is for the tailnet only, and only this crown answers
        for it.
      '';
    };
  };

  vine.options = {
    board = lib.mkOption {
      type = t.enum boards;
      description = "What the vine is made of.";
    };
    stateVersion = lib.mkOption {
      type = t.str;
      example = "26.11";
      description = "The nixos release the vine was first installed with.";
    };
    wifi = lib.mkOption {
      type = t.bool;
      default = false;
      description = ''
        Join a wifi network, for when there is no cable to hand. The network
        itself is not in the fleet: kudzu-provision --wifi puts it on the
        card. Only for a board with a wifi chip that works.
      '';
    };
    cableAddress = lib.mkOption {
      type = t.nullOr t.str;
      default = null;
      example = "192.168.7.4/24";
      description = ''
        A fixed address beside dhcp, for a cable straight to a dev machine.
        Give that end an address on the same network.
      '';
    };
  };
in
{
  options = {
    domain = lib.mkOption {
      type = t.str;
      example = "example.com";
      description = ''
        Domain every kudzu name is under: <site>.<domain>, and
        <site>.<vine>.<domain> on a network that has a vine but does not
        use it for dns.
      '';
    };
    tailnet = lib.mkOption {
      type = t.str;
      example = "example.ts.net";
      description = "MagicDNS suffix of the tailnet the vines and crowns are on.";
    };
    checkName = lib.mkOption {
      type = t.str;
      default = "kudzu-check";
      description = ''
        <checkName>.<domain> answers a fixed line on every crown. The
        kudzu.local page loads it to tell whether a device uses a vine for
        dns.
      '';
    };
    dashboardName = lib.mkOption {
      type = t.str;
      default = "kudzu";
      description = "<dashboardName>.<domain> is the dashboard that lists every site. Every crown serves it.";
    };
    deployKeys = lib.mkOption {
      type = t.listOf t.str;
      default = [ ];
      description = ''
        Public ssh keys that get in to every vine as root, which is how a
        deploy reaches one. A vine has no other way in.
      '';
    };
    crowns = lib.mkOption {
      type = t.attrsOf (t.submodule crown);
      default = { };
      description = "The machines that serve sites, by name.";
    };
    vines = lib.mkOption {
      type = t.attrsOf (t.submodule vine);
      default = { };
      description = "The machines that sit on other people's lans, by the name each has on the tailnet.";
    };
  };
}
