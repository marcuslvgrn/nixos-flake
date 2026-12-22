{
  config,
  lib,
  hostSettings,
  ...
}:
let
  cinnamonEnabled =
    #if hostSettings.defaultPkgChannel == "stable" then
      config.services.xserver.desktopManager.cinnamon.enable;
    #else
    #  config.services.desktopManager.cinnamon.enable;
in
{
  config = lib.mkIf cinnamonEnabled {
    desktopEnvironment.enable = true;
    services = {
      xserver.enable = true;
      displayManager.gdm.enable = true;
    };
  };
}
