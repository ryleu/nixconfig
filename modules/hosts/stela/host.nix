# thinkpad for dev + work
{
  hosts.stela = {
    stateVersion = "24.11";

    parts = {
      base = { };
      uefi = { };
      splash = { };
      desktop = { };
      dev = { };
      work = { };
      gaming = { };

      session.kind = "greeter";
      network = {
        # networkmanager was having issues waking from suspend
        stack = "networkd";
        wifi = "iwd";
      };
      disk.encrypted = true;

      printing = { };
      power-keys = { };
      fingerprint = { };
      face-unlock.camera = "/dev/v4l/by-path/pci-0000:c4:00.4-usb-0:1:1.2-video-index0";
      bitwarden-bridge = { };
      music = { };
      kudzu-deploy-key = { };
    };

    users = {
      # personal account
      ryleu.parts = {
        ryleu-keys = { };
        ryleu-browser = { };
        ryleu-apps = { };
        discord = { };
        minecraft = { };
        ebooks = { };
        cache-push = { };
        # TODO: off until monument is set up again. it needs a new
        # certificate, key and folder password in secrets/ryleu.yaml first
        # syncthing = {
        #   # TODO: migrate to new hostname
        #   folderName = "ethernet-port";
        #   sopsFile = ../../../secrets/ryleu.yaml;
        #   cert = "syncthing-cert-stela";
        #   key = "syncthing-key-stela";
        #   password = "syncthing-password";
        # };
      };

      # work account
      wyleu.parts = {
        wyleu-keys = { };
        cac-browser = { };
        horizon = { };
        work-tools = { };
      };
    };
  };
}
