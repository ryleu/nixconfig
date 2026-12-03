# cubecoders AMP game server panel
# https://github.com/MitchTalmadge/AMP-dockerized
{
  requires.amp = [ "caddy" ];

  settings.amp =
    { lib, ... }:
    {
      options = {
        webPort = lib.mkOption {
          type = lib.types.port;
          default = 8080;
          description = ''
            Port for the web interface. Only read when the main instance is
            first created; change it inside AMP after that.
          '';
        };
        httpsPort = lib.mkOption {
          type = lib.types.port;
          default = 8443;
          description = "Port caddy serves the web interface on, over https.";
        };
        lanPorts = lib.mkOption {
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                from = lib.mkOption { type = lib.types.port; };
                to = lib.mkOption { type = lib.types.port; };
              };
            }
          );
          default = [ ];
          example = [
            {
              from = 25565;
              to = 25600;
            }
          ];
          description = ''
            Port ranges (tcp and udp) to open on every interface, for game
            servers that the lan or a router port forward should reach.
          '';
        };
      };
    };

  flake.modules.nixos.amp =
    { config, ... }:
    let
      amp = config.parts.amp;
      dataDir = "/var/lib/amp";
    in
    {
      # default admin password
      age.secrets.amp-env.file = ../../../secrets/obelisk-amp-env.age;

      # service user for running the container
      users.users.amp = {
        isSystemUser = true;
        uid = 2001;
        group = "amp";
        home = dataDir;
      };
      users.groups.amp.gid = 2001;

      # data subvolume
      parts.disk.extraSubvolumes."@amp" = {
        mountpoint = dataDir;
        mountOptions = [
          "compress=zstd"
          "noatime"
        ];
      };

      systemd.tmpfiles.rules = [ "d ${dataDir} 0750 amp amp -" ];
      # don't start unless the subvol is set up
      systemd.services.podman-amp.unitConfig.RequiresMountsFor = dataDir;

      virtualisation.oci-containers.containers.amp = {
        image = "docker.io/mitchtalmadge/amp-dockerized:latest";
        volumes = [ "${dataDir}:/home/amp" ];
        environment = {
          UID = toString config.users.users.amp.uid;
          GID = toString config.users.groups.amp.gid;
          PORT = toString amp.webPort;
        };
        environmentFiles = [ config.age.secrets.amp-env.path ];
        # host MAC address now
        extraOptions = [ "--network=host" ];
      };

      parts.caddy.sites.amp = {
        # AMP only works at the top level
        port = amp.httpsPort;
        upstream = "localhost:${toString amp.webPort}";
        description = "Game server panel";
        icon = "mdi-gamepad-variant";
      };

      networking.firewall = {
        allowedTCPPortRanges = amp.lanPorts;
        allowedUDPPortRanges = amp.lanPorts;
      };
    };
}
