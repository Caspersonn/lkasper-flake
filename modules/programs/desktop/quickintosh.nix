{ inputs, ... }: {
  flake.modules.nixos.quickintosh = { config, lib, pkgs, ... }:
    let
      riceUser = config.quickintosh.user;
      riceHome = config.users.users.${riceUser}.home;
    in {
      imports = [ inputs.quickintosh.nixosModules.default ];
      services.displayManager.gdm.enable = true;
      services.displayManager.defaultSession = "hyprland";
      services.gvfs.package = pkgs.gvfs;
      environment.etc."udev/rules.d/70-quickgaming-input.rules".enable = lib.mkForce false;
      services.udev.extraRules = ''
        KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess"
      '';
      quickintosh = {
        enable = true;
        user = "antonia";
        discord = { enable = true; clients = [ "canary" ]; };
      };
      system.activationScripts.quickintosh-active-shell = {
        deps = [ "users" ];
        text = ''
          install -d -o ${riceUser} -g users -m 0755 "${riceHome}/.local/state/nixos-rice"
          if [ ! -e "${riceHome}/.local/state/nixos-rice/active-shell" ]; then
            printf 'quickintosh\n' > "${riceHome}/.local/state/nixos-rice/active-shell"
            chown ${riceUser}:users "${riceHome}/.local/state/nixos-rice/active-shell"
          fi
        '';
      };
    };
}
