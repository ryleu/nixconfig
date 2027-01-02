# the serial consoles of other machines, each through a usb serial adapter
# and a null modem cable. over ssh to this machine:
#
#   console-<machine>
#
# ctrl-t q leaves. an account has to be in the dialout group to open a port.
# the machine on the other end has to put a console on its serial port at the
# same speed, as modules/hosts/monument/console.nix does
{
  settings.lights-out =
    { lib, ... }:
    {
      options.consoles = lib.mkOption {
        default = { };
        example = {
          monument.device = "/dev/serial/by-id/usb-FTDI_FT232R_USB_UART_A1B2C3D4-if00-port0";
        };
        description = "The machines whose serial consoles are plugged in to this one, by name.";
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              device = lib.mkOption {
                type = lib.types.str;
                example = "/dev/ttyUSB0";
                description = ''
                  The adapter's port. /dev/ttyUSB0 is enough for one adapter.
                  With more than one, use the names in /dev/serial/by-id,
                  which do not change with the order they are plugged in.
                '';
              };
              baud = lib.mkOption {
                type = lib.types.ints.positive;
                default = 115200;
                description = "Speed of the line. Both ends have to agree.";
              };
            };
          }
        );
      };
    };

  flake.modules.nixos.lights-out =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      environment.systemPackages = [
        pkgs.tio
      ]
      ++ lib.mapAttrsToList (
        name: console:
        pkgs.writeShellScriptBin "console-${name}" ''
          exec ${pkgs.tio}/bin/tio --baudrate ${toString console.baud} ${lib.escapeShellArg console.device} "$@"
        ''
      ) config.parts.lights-out.consoles;
    };
}
