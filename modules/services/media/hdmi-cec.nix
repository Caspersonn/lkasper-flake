{ inputs, ... }:
{
  flake.modules.nixos.media-cec = { config, lib, ... }:
    let
      cfg = config.lkasper.mediaCenter.cec;
    in
    {
      assertions = [
        {
          assertion = !cfg.enable || cfg.device != "";
          message = "lkasper.mediaCenter.cec.device must name a verified CEC path when CEC is enabled.";
        }
      ];
    };
}
