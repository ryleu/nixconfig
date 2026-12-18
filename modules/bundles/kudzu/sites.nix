# where a service says it exists. kudzu gives it a name, a certificate and a
# place on the dashboard:
#
#   requires.<part> = [ "kudzu" ];
#   parts.kudzu.sites.<name> = { upstream = "localhost:1234"; };
#
# the service is then at https://<name>.<domain> for every device on the
# tailnet. it stays off other people's networks until the machine's
# kudzu-trellis settings list it under `expose`
{
  settings.kudzu =
    { lib, ... }:
    {
      options.sites = lib.mkOption {
        default = { };
        description = "Services to serve over https, by name.";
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
                description = "One line about the service, for the dashboard.";
              };
              icon = lib.mkOption {
                type = lib.types.str;
                default = "mdi-web";
                description = "Icon for the dashboard.";
              };
            };
          }
        );
      };
    };
}
