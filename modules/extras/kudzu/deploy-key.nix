# the key `deploy` logs in to kudzu machines with, as root, so a deploy asks
# for no password. runners let its public half in because the fleet lists it.
# trellises here let it in below. the private half is a secret that dev
# machines plug in:
#
#   parts.kudzu-deploy-key = { };
#
# every account on such a machine can then `ssh <runner>` and be root there
{ inputs, lib, ... }:
let
  public = [
    "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAmZ+kC/icL0J9APYpaBomUtEisUGByWfis3qN7zeLLSFpl161lzb2oqU0WbjsRxinemOQVIWBl70oxDWLgY9bvM34S6orEYbGff15YqqZTirNjTxqlS0PbJRIbHbzda24YBYCc7QQMH6BMlJLqwGP+tw3g1k/WuGMuSQME85ThfekB3FYhuVbhSvKyIw0vtEihZjWADUSsL2vDF7UdFdmu9y66q1l7n1bHqomTYdo4wgU8NPxOCT+uFQ9A+8QrBBxjFjbqtnm8DcYDsYFOIIZXVNxkyvA3ibeNvHWiWUAV+6HNg3ibKc4LzSWyuo5UiL1kHd3p8jMEspHPOcerE5BfIRZZnlpjn5weZWpjFUE75h0TQR2Pcrph0X5ofwcN0/6LEVdxt29/OujoI/ms9zgK23PZw+jXflhQCUnQMAVRkvhjFxgQ0QdAFNNuJr5gOfA8gB2XR1+piP5/Q8MVuzxh6V7AWvl2x03slz2QNNkeUAFDg+e4AglCORv5053K85GBgfxLvuX2r6ijg2ZINMiQ8BugAVwVpJ3qqhG3m0IElub3RohMRXo8suAUXJ7bGRFwa6zlS9nDSNdRJJRHbyyL1zser1ZQefnG1OgLiI0ZEWw0RyokJ5OGgIq8BH8Nde0/SkASqJRxB6fo2tVAbu5uE4Yu891c7jdTJ0GQLfaAzDyiPAOFKMDjA73maa+Bxsx8zXzF8C4c1KTYSMHDaPRWjIdxk3xfOSJzrQR7U0QvOYkkBUH7fOZX2Llb5sfUcLXKhrN2T1VYhkolagghVgNwwMMGHGD8Ka9p9KzuZm2rCha0jBVvNvp5In7Wy9/k5vvQUtadSAxyZaM8BpWXHk4fzzDR2E1HCYJHLqeoxGSNFi3Kvk21BlQKy+/2xcB2iRpqXTtNcL2icR9MtmwRkJzPnAGw8mthC2coK4Gm/Socj1eueyZay7gSq39zaNrWI0fkYg8Fdltg25OKbNBV47SOcoUyGB+Dc3y3pvo4YOAlVjZB9i4itHsZItYaTuEH26HeHRV4XO8GNBD+Kxq9lQa8kZGASWkIDd9ui3DZ5j3qWs1o+euKafYfKhJ96UrgOGlxeLfRTTiM43HTU8t56Z+9yuE4zdVtuqMtinGb0XrUITgg/A7pG+Eh+FhB8QjovrhDh6qz7nMSLVVtXtJ8qMrHZmk3Z8r+kAQl//frULNpDTusua0cE5ekUL5tX+X/qvB9cFeDoi8CA4mlEYgEPgWbPQOIo5DK3K0HLwP0GEHT9tuGmNrR2KkfbdVqRWHCKBSym7wj8VM1qlA53nfhPmXx3kk22NkVLpq1QZ6vemBwxYewx2qDhzjW81NL6Zc/2C8Qz98buUv6ZWogIibt2wTYMCfbv7Dv8Ed/g8jxcf3Xfnb/KQsGO6r9phQeHuJPdFYUp6QpBQOSXprzr2kqBX4NMJFENfgLqGE7BXCtwS4DpJvtWx8Ni0VOGmVuHLU4V+VACwUTjvkL76ZmDLSaMrKb7Jgkfe3pb+i3Vd3fzCJ/rhhOMJ59KMaKOam0YcsnInE87a5R/yPXnEKVTlhViWquvjwKiV65OQ2GbgWpXTBD7iuyUROzMzzvhMUG4fqz73u0mYwI0LdjHvpEa3tjN8ts3Jw0QoQElbE49yNF+dASDWtOh3HiHjiDzJTHZq0FgL6RtFEJw3J0OgsAxBDh2tf661UsXFhb8ihtl0SqVYVUA7I7ELXA9zsUFUG0YV6Li7JUX1yQz+ibEhWwvtJKgRmy2QkowFFf/nDMz9O9LEA6GpAE0m5FbE62wbW3YB0hCLU kudzu-deploy"
    # TODO: the key from before the rotation. drop it once every runner and
    # trellis has been deployed with the one above
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDd9O5jj0DEkA0KN7pRjO6vUpY0T/xpQN37RrtL4bkQ7 kudzu-deploy"
  ];
  keys = [
    "/run/secrets/kudzu-deploy-key"
    "/run/secrets/kudzu-deploy-key-old"
  ];
  runners = lib.attrNames (inputs.fleet.fleet.runners or { });
in
{
  flake.modules.nixos.kudzu-deploy-key = {
    # owned by root, so ssh does not mind that the whole wheel group can read
    # it, and every account that deploys can use the one copy
    sops.secrets =
      let
        shared = {
          sopsFile = ../../../secrets/deploy.yaml;
          mode = "0440";
          group = "wheel";
        };
      in
      {
        kudzu-deploy-key = shared;
        kudzu-deploy-key-old = shared;
      };
  };

  # every runner, by its tailnet name and by its name on a lan. `deploy` goes
  # through ssh, so this is also how it finds the key
  flake.modules.homeManager.kudzu-deploy-key = lib.mkIf (runners != [ ]) {
    programs.ssh.settings.${lib.concatMapStringsSep " " (name: "${name} ${name}.local") runners} = {
      User = "root";
      IdentityFile = keys;
      IdentitiesOnly = true;
    };
  };

  # `deploy` comes in to a trellis as root with the same key, and only over
  # the tailnet. the server bundle lets no one be root otherwise
  flake.modules.nixos.kudzu-trellis =
    { lib, ... }:
    {
      users.users.root.openssh.authorizedKeys.keys = public;
      services.openssh.settings = {
        PermitRootLogin = lib.mkForce "prohibit-password";
        AllowUsers = [
          "root@100.64.0.0/10"
          "root@fd7a:115c:a1e0::/48"
        ];
      };
    };
}
