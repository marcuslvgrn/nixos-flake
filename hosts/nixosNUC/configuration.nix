{
  ...
}:
{
  imports = [
    ./hw.nix
    ./disk-config.nix
  ];

  services.desktopManager.gnome.enable = true;
  omarchy = {
    enable = false;
    plymouth.enable = false;
  };

  shutdownApp.enable = true;

  ssd.enable = true;
  kodi.enable = true;

  # Autologin a user
  services.displayManager = {
    autoLogin.enable = true;
    autoLogin.user = "lovgren";
  };

}
