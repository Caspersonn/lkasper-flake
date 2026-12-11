{ inputs, ... }: {
  flake.modules.nixos.hardware-printing = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      cups-brother-dcpl3550cdw
      cups-filters
    ];

    services.printing = {
      enable = true;
      drivers = [
        pkgs.cups-brother-dcpl3550cdw
        pkgs.cnijfilter2 # Canon PIXMA (MG3650 etc.)
      ];
    };

    services.avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
  };
}
