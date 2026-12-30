{ inputs, self, ... }:
let
  hostname = "technative-casper";

in
{
  flake.nixosConfigurations.${hostname} = inputs.self.lib.makeNixos {
    inherit hostname;
    system = "x86_64-linux";
  };

  flake.homeConfigurations = {
    "casper@${hostname}" = self.lib.makeHomeConf {
      inherit hostname;
      imports = with inputs.self.modules.homeManager; [ casper ];
    };
    "lucak@${hostname}" = self.lib.makeHomeConf {
      username = "lucak";
      homedir = "/home/lucak";
      inherit hostname;
      imports = with inputs.self.modules.homeManager; [ lucak ];
    };
  };

  casper.nebula.nodes.technative-casper = {
    address = "10.123.0.53";
    groups = [ "workstations" ];
  };

  casper.backup.clients.technative-casper = { };

  casper.wol = {
    client = true;
  };

  flake.modules.nixos.technative-casper =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      imports = with inputs.self.modules.nixos; [
        inputs.spicetify-nix.nixosModules.default

        inputs.lkasper-hyprland.nixosModules.lkh-system
        inputs.lkasper-hyprland.nixosModules.lkh-hyprland

        inputs.nixos-hardware.nixosModules.framework-13-7040-amd

        # System Configuration
        system-default
        locale
        boot
        networking
        graphics
        audio
        bluetooth
        xserver
        openssh
        nixpkgs
        age
        remote_builder
        fonts

        # Hardware
        hardware-frameworkmisc
        hardware-frameworkfingerprint

        # Home manager
        hm-nixos
        hm-users
        casper

        # Desktop Environment
        hyprland

        # Programs - CLI Tools
        cli-tools

        # Programs - Development
        dev-android
        dev-git
        dev-languages
        dev-lsp
        dev-ai

        # Programs - GUI Apps
        gui-apps
        chromium
        spotify
        bambu-labs

        # Programs - Work
        technative

        # Programs - System
        hardware-utils
        disk-utils
        fonts
        nix-ld

        # Services
        resolved
        tailscale
        networking-nebula
        networking-nebula-arcana
        backup-restic-home
        docker
        mysql
        openvpn
        wireguard
        neo4j
        hardware-printing
        reverse-proxy-claude
        cato-client
        linny-mcp
        #llama-cpp
        cv-luca
        opencode-server
        lkasper-flake-sync

        # System
        secrets
        hardware-udevddcutil
        kdeconnect
        hardware-wol
        hardware-fwupd
      ];

      # State version
      system.stateVersion = "25.11";

      # Host-specific configuration
      networking.hostName = "technative-casper";

      # WireGuard
      custom.wireguard.privateKeySecret = "wireguard";
      custom.wireguard.secretFile = "${inputs.secrets}/wireguard-private.age";

      # LUKS encryption (host-specific)
      boot.initrd.luks.devices."luks-f7326c24-daa8-457b-80b6-a47a0fe8f82c".device =
        "/dev/disk/by-uuid/f7326c24-daa8-457b-80b6-a47a0fe8f82c";

    };
}
