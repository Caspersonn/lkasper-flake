{ inputs, self, ... }:

let
  hostname = "gaming-casper";

in
{
  flake.nixosConfigurations = {
    gaming-casper = self.lib.makeNixos {
      inherit hostname;
      system = "x86_64-linux";
    };
  };

  flake.homeConfigurations = {
    "casper@${hostname}" = self.lib.makeHomeConf {
      inherit hostname;
      imports = with inputs.self.modules.homeManager; [ casper ];
    };
  };

  casper.nebula.nodes.gaming-casper = {
    address = "10.123.0.51";
    groups = [ "workstations" ];
  };

  casper.backup.clients.gaming-casper = { };

  casper.wol = {
    interface = "enp8s0";
  };

  flake.modules.nixos.gaming-casper =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      imports = with inputs.self.modules.nixos; [
        inputs.spicetify-nix.nixosModules.default

        # lkasper-hyprland
        inputs.lkasper-hyprland.nixosModules.lkh-system
        inputs.lkasper-hyprland.nixosModules.lkh-hyprland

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
        docker

        # Hosts the kaito VM (bridge br0, USB dongles, disk on /mnt/Second Drive)
        kaito-vm-host

        # Home manager
        hm-nixos
        hm-users
        casper

        # Remote building
        remote_builder
        binary-cache-signing

        # Desktop Environment
        hyprland

        # Programs - CLI Tools
        cli-tools

        # Programs - Gaming
        gaming
        steam
        retroarch

        # Programs - dev
        dev-git
        dev-lsp
        dev-languages

        # Programs - GUI Apps
        gui-apps
        spotify

        # Programs - System
        hardware-utils
        disk-utils
        fonts
        dev-ai

        # Services
        hardware-coolerd
        resolved
        networking-nebula
        networking-nebula-arcana
        backup-restic-home
        ollama
        flatpak
        lact
        wireguard
        opencode-server
        cobbleverse
        lkasper-flake-sync
        #postgres

        # System
        secrets
        hardware-udevskylanders
        hardware-udevddcutil
        hardware-udevlogitechwheel
        hardware-udevdisablemouse
        hardware-wol
      ];

      # WireGuard
      custom.wireguard.address = "10.100.0.4/24";
      custom.wireguard.privateKeySecret = "wireguard-gaming-casper";
      custom.wireguard.secretFile = "${inputs.secrets}/wireguard-private-gaming-casper.age";

      #networking.firewall.allowedUDPPorts = [ 27015 27016];

      # State version
      system.stateVersion = "26.05";

      # Host-specific configuration
      networking.hostName = "gaming-casper";

      # AMD GPU driver (host-specific)
      services.xserver.videoDrivers = [ "amdgpu" ];

      # Xbox Wireless Controller over Bluetooth
      hardware.bluetooth.settings.General = {
        Privacy = "device";
        JustWorksRepairing = "always";
        FastConnectable = true;
      };
      hardware.bluetooth.input.General.ClassicBondedOnly = false;

      services.wivrn = {
        enable = true;
        openFirewall = true;
        autoStart = true;
        steam.importOXRRuntimes = true;
      };

      environment.systemPackages = [
        pkgs.xrizer
        pkgs.openxr-loader
      ];

      # Storage and USB management (host-specific)
      services.udisks2.enable = true;
      security.polkit.enable = true;
    };
}
