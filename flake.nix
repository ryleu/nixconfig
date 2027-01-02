{
  description = "Configuration flake for ryleu's machines";

  inputs = {
    # allow submodules like ./secrets/
    self.submodules = true;

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # provides openssl 3.0 for the horizon client's opensc pkcs11 module
    openssl30_pkgs.url = "github:NixOS/nixpkgs/nixos-24.05";

    # styling
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    systems.url = "github:nix-systems/default";

    # hardware presets
    hardware.url = "github:nixos/nixos-hardware";

    # secrets
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # secure boot
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # still not in nixpkgs because screw you
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    calibre-plugins.url = "github:nydragon/calibre-plugins";

    # patches the spotify client so stylix can color it
    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.systems.follows = "systems";
    };

    # funny dynamic wallpaper
    mcwall = {
      url = "github:ryleu/mcwall";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Steam Game Mode
    jovian = {
      url = "github:Jovian-Experiments/Jovian-NixOS";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # declarative disk layouts
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # push builds to servers
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # kudzu itself: its packages, its nixos modules and its tests
    kudzu = {
      url = "path:./kudzu";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # the runners and trellises on this tailnet. the runners are built there.
    # a trellis here is told about the rest by modules/extras/kudzu
    fleet = {
      url = "path:./fleet";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.kudzu.follows = "kudzu";
      inputs.deploy-rs.follows = "deploy-rs";
    };

    # ./modules has flake parts modules
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
