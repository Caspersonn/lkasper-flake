{
  description = "Personal config on current stable 26.11";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs2405.url = "github:NixOS/nixpkgs/nixos-24.05";
    unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    agenix.url = "github:ryantm/agenix";
    secrets = {
      url = "git+ssh://git@github.com/Caspersonn/lkasper-flake-secrets";
      flake = false;
    };
    bmc.url = "github:wearetechnative/bmc";
    race.url = "github:wearetechnative/race";
    jsonify-aws-dotfiles.url = "github:wearetechnative/jsonify-aws-dotfiles";
    nixpkgs-cosmic.follows = "nixos-cosmic/nixpkgs";
    nixos-cosmic.url = "github:lilyinstarlight/nixos-cosmic";
    stylix.url = "github:danth/stylix/release-25.11";
    slack2zammad.url = "github:wearetechnative/slack2zammad";
    dirty-repo-scanner.url = "github:mipmip/dirty-repo-scanner";
    swww.url = "github:LGFae/swww";
    nixvim.url = "/home/casper/git/gh.caspersonn/nixvim";
    openspec.url = "github:Fission-AI/OpenSpec";
    spicetify-nix.url = "github:Gerg-L/spicetify-nix";
    ssmsh.url = "github:torreirow/ssmsh";
    walker = {
      url = "github:abenz1267/walker";
      inputs.elephant.follows = "elephant";
    };
    elephant.url = "github:abenz1267/elephant";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    vogix16.url = "github:i-am-logger/vogix16";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    homeage = {
      url = "github:jordanisaacs/homeage";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixtendo-switch = {
      url = "github:nyawox/nixtendo-switch";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    monitoring.url = "github:wearetechnative/monitoring";
    import-tree.url = "github:vic/import-tree";
    pokemon-tracker.url = "github:Caspersonn/pokemon-tracker";
    lkasper-hyprland = {
      url = "github:caspersonn/lkasper-hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    teejay.url = "github:mipmip/teejay";
    specgetty.url = "github:mipmip/specgetty";
    rme.url = "github:mipmip/rme";
    hip.url = "github:mipmip/hip";
    quiqrpkg.url = "github:mipmip/nixpkgs/quiqr-in-nixpkgs";
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
    aws-tui.url = "github:Caspersonn/aws-tui";
    mip-rs.url = "github:mipmip/mip.rs";
    meridian.url = "github:rynfar/meridian";
    ragenx.url = "github:torreirow/ragenx";
    hm-ricing-mode.url = "github:mipmip/hm-ricing-mode";
    soltty.url = "github:torreirow/soltty";
    opencode-v2.url = "github:anomalyco/opencode";
    linny-mcp.url = "github:linden-project/linny-mcp-server";
    quickintosh.url = "github:Quickintosh/quickintosh/38ddaf478728cf3669aca791618bb8a8dd13a676";
  };

  outputs = inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        flake-parts.flakeModules.modules
        inputs.home-manager.flakeModules.home-manager
        (inputs.import-tree ./modules)
      ];

      systems = [ "x86_64-linux" "aarch64-linux" ];
    };
}
