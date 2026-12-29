{
  pkgs,
  ...
}:

{
  imports = [
    ./hw.nix
  ];

  services.desktopManager.gnome.enable = true;
  services.tailscale.enable = true;
  services.printing.enable = true;
  ai-tools.gui.enable = true;
  nextcloud-client.enable = true;
  home-manager.users.lovgren.dconf.settings = {
    "org/gnome/desktop/peripherals/mouse" = {
      accel-profile = "adaptive";
      speed = -0.2;
    };
  };

  # Enable teamviewer
  services.teamviewer.enable = true;

  #magicMouseGestures = {
  #  enable = true;
  #  user = "lovgren";
  #};

  # Override firefox.desktop for this host, keeping the normal Firefox menu entry.
  home-manager.users.lovgren.xdg.dataFile."applications/firefox.desktop".text =
    let
      firefoxIntel = "${pkgs.coreutils}/bin/env MOZ_ENABLE_WAYLAND=0 DRI_PRIME=pci-0000_00_02_0 MOZ_DRM_DEVICE=/dev/dri/intel-render LIBVA_DRIVER_NAME=iHD ${pkgs.firefox}/bin/firefox";
    in
    ''
      [Desktop Entry]
      Type=Application
      Name=Firefox
      GenericName=Web Browser
      Comment=Firefox with Intel GPU acceleration via XWayland
      Exec=${firefoxIntel} --name firefox %U
      Icon=firefox
      Terminal=false
      StartupNotify=true
      StartupWMClass=firefox
      Categories=Network;WebBrowser;
      MimeType=text/html;text/xml;application/xhtml+xml;application/vnd.mozilla.xul+xml;x-scheme-handler/http;x-scheme-handler/https
      Actions=new-private-window;new-window;profile-manager-window;

      [Desktop Action new-private-window]
      Name=New Private Window
      Exec=${firefoxIntel} --private-window %U

      [Desktop Action new-window]
      Name=New Window
      Exec=${firefoxIntel} --new-window %U

      [Desktop Action profile-manager-window]
      Name=Profile Manager
      Exec=${firefoxIntel} --ProfileManager
    '';

  startFirefoxAtLogin = true;

  # Autologin a user
  services.displayManager = {
    autoLogin.enable = true;
    autoLogin.user = "lovgren";
  };
}
