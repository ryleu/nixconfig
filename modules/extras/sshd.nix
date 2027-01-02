# enable ssh and explode skids. the server and lights-out bundles have this,
# and so can any machine that is only reached over ssh:
#
#   parts.sshd = { };
{
  flake.modules.nixos.sshd = {
    services = {
      fail2ban = {
        enable = true;
        # Ban IP after 5 failures
        maxretry = 5;
        ignoreIP = [
          "100.109.0.71/32"
        ];
        bantime = "24h"; # Ban IPs for one day on the first ban
        bantime-increment = {
          enable = true; # Enable increment of bantime after each violation
          formula = "ban.Time * math.exp(float(ban.Count+1)*banFactor)/math.exp(1*banFactor)";
          maxtime = "168h"; # Do not ban for more than 1 week
          overalljails = true; # Calculate the bantime based on all the violations
        };
      };

      openssh = {
        enable = true;
        ports = [ 22 ];
        # clients can check w. post-quantum keys as well
        hostKeys = [
          {
            type = "mldsa44-ed25519";
            path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
          }
          {
            type = "ed25519";
            path = "/etc/ssh/ssh_host_ed25519_key";
          }
          {
            type = "rsa";
            bits = 8192; # bigger is better
            path = "/etc/ssh/ssh_host_rsa_key";
          }
        ];
        settings = {
          # only allow post-quantum hybrid keys
          KexAlgorithms = [
            "mlkem768x25519-sha256"
            "sntrup761x25519-sha512"
            "sntrup761x25519-sha512@openssh.com"
          ];
          PasswordAuthentication = false;
          AllowUsers = [
            "ryleu"
            "wyleu"
          ];
          PermitRootLogin = "no";
        };
      };
    };
  };
}
