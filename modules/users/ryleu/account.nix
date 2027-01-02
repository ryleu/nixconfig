{
  flake.modules.homeManager.ryleu = {
    imports = [
      (_: {
        programs = {
          git = {
            settings = {
              commit.gpgsign = true;
              gpg.format = "ssh";
              user = {
                signingkey = "~/.ssh/github";
                email = "69326171+ryleu@users.noreply.github.com";
                name = "ryleu";
              };
              # fetch github over https, push over ssh
              url."ssh://git@github.com".pushInsteadOf = "https://github.com";
            };
          };
        };
      })
    ];

    home = {
      username = "ryleu";
      homeDirectory = "/home/ryleu";
      stateVersion = "25.11";
    };
  };

  flake.modules.nixos.ryleu =
    { pkgs, ... }:
    {
      users.users.ryleu = {
        isNormalUser = true;
        description = "Riley";
        extraGroups = [
          "wheel"
          "docker"
          "input"
          "kvm"
          "i2c"
          "libvirtd"
          "dialout"
          "video"
          "render"
        ];
        shell = pkgs.zsh;
        hashedPassword = "$y$j9T$zyMzCj7.LtjPiuCS5.XQK.$oGM3MZxbn99H0xWx7mdBcAX.RqiDS5FStYMNcCIM0v3";
        # only matters on machines that run sshd (the server bundle)
        openssh.authorizedKeys.keys = [
          "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAtZxm2grDLhqrsnawpOyj5Jf5n717v6M7FcXNFUVNgdjp6+FIxJFZ49bxhjXGksuL//svLty0l/Wk19qqdDgfP5eHfoDVItERp8NWV0iP93RlO5lSU0pE+XUMi4cf1X1rI+8R8njGR0ohqWYD8n21czL+LyqUhPTH4BpBiWoj5ZicI+J48sb1Vo8vbselZdPecQZ3OrpHUVVtGZ2+ovySKdKMyCwkD90BCgMige0/dJCy3A77EhS/fvgZwU62mmOkbRtbidyXg9ryzry85ehttX30i3gq7Rp/z8JUHPaRRRgLstvO/gSZubUujnnNo5nyM/z44TmXwHBPxe6CwamvnDd1e3Vx4pDmWzmCq75vKYYqe3yA7+uH3TNaxrywd6uiGepS5igEHcTPSEnNUiImllmaXOZtRQSmhB0ZIfA/21vI95gK1juvpjnaNQdJaKV76CfmXgnknyWKdB7knpgxzrAVhA7CNBTllGtUEbJ1iCn3Z8TCFknIKKZ0gJWBpiE8lllivVC13vHVvWxq9Rot8K69NjfWZmwx+lNqK1P3p0RUGCjcTrVhwwEYBnKvj7VpT7hbL4u5t2yttoXnKaRZmv15C1BkqC72XkT37WLv6e05DWpEgUt3UyWDNbP5hL2sQW9NwIxa7YmCVtbm75UEFLtwjMvVK6lECDaukvqzAjK0w4bofyWs0QAptwrJTWD6yT9vFlyhx/iKu/U58EVzWcEpZfuO+FL7/VtT5k89E7R96xr3z3JEbEFABOEyK4bEuVlJD+txP3knN053WI9MO/qF4yRFdwY1xHpGdIpG8GvxialbNgN9myILV2h/rIB5HuMOuBGc8lcDaUgweVoOL6ytyAQpMVp0sv8kSYsEwI/qCSTVAbYkxPl18hEtLEmgNaodG7ilm/1Jg6mttPwNSe0YQeLgDNmJR7NwY92jmehj6RuAWKIj92HJJzkOQen9AE49zfAtwCfIhWVbAkEEGu87zkHkfKX/bNLbL+7NOAZxnNpxZLnOh0WL6uA3/+OSz96caauREqYJ2tkT7VLEC648jKdbiiqk1qljwZkVr/dD0WjOve1Bup/Pr5dqfiK9Q8SNyVrMZc5Yo9GETv+zjHjascHmLxv5kTrzUFH4ffsIX+FuqqYS29G9zZ5gFa0Stx3WavMKII8mxLzRPKvaUjRbs/7qqfcgJ5DQL7hIw2RxidFnIiFON+fSCyPdysir/9lV49lo7bzhfUSw5RaqAe64kKnMlo07RM2bjiLXrwE33/eOTyud/8sQ6uOqW1zSTa26jAKQCmAauqjymxidp0Cyq3MpAo9F0r7pT8HHogPeYPR5PQlkFBgQaTQOnvwnIGxgs3GmooP5WGI9dCvYa9jP42IroU+JxV/BW6c2NAAPJhS4VOM/XBDwxNTrV0T4qX6GwsiAkD4fmjt9GYNvYWPfX6TkCdVJwSBzOJABuUzqvDnv00nWHdZUI5uKQj5f2wJQuce0pdnp0UGJI/I9doYIioRHKd4Y7ZbBlz061Z1jfHiVYD+nIiZLMv20ToUsAIMzwNhsue4oAy0HTLXYxzLV8qZl42sfFNjY8P9hy7Dsebx3c/XZJNv9f8n1Npn12GPPuEr+KHf/hAOAHj+lD7pS/dGT8LeAU+Xo/Rp+mo5aYGXb7VKu84P90Fnhz/Odso5Fd4Rfz740ABmCWxh0iA/UUdX7i+HE9zbCQt+uKCAC0an7EYRtrHwfpvE1Y4Hpy/UTmljoKZEtbq69X+tzk/UEXR4dDmjTGqI4QpbhVKdBs7qDEgCii7pId7H32XFu ryleu"
          # TODO: the key from before the rotation. drop it once nothing logs
          # in with it
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPn/d2gkRPiBxJbFC5PHdusFRH2hA0MpszwLl5xDIppb riley@ryleu.me"
        ];
      };
    };
}
