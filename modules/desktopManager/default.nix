{
  config,
  lib,
  pkgs,
  ...
}:
with lib;
{
  options = {
    desktopEnvironment.enable = lib.mkEnableOption "shared desktop environment support";

    # Keep these enabled by default to preserve the existing desktop package set.
    spotify.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install Spotify on desktop environments.";
    };

    protonVpn.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install Proton VPN on desktop environments.";
    };
  };

  config = lib.mkIf config.desktopEnvironment.enable {
    programs.firefox = {
      enable = true;
      package = pkgs.firefox;
      languagePacks = [
        "sv-SE"
        "en-US"
      ];
    };

    services.xserver.xkb.layout = "se";

    # Bluetooth
    hardware.bluetooth.enable = true;
    hardware.bluetooth.powerOnBoot = true;

    # Common graphical applications and utilities.
    environment.systemPackages = with pkgs; [
      # Browsers
      chromium
      microsoft-edge
      #brave
      # For printers
      cups
      # Media streaming
      yt-dlp # Download YouTube videos
      # Network tools
      fragments # Torrents
      cifs-utils # Mount network drives
      # Bluetooth tools
      bluez
      bluez-tools
      # Devices
      libinput
      # Editors
      gimp # Image editor
      # Office programs
      libreoffice
      # Webcam
      cheese
    ]
      ++ lib.optionals config.spotify.enable [ pkgs.spotify ]
      ++ lib.optionals config.protonVpn.enable [ pkgs.proton-vpn ];

    services.libinput.enable = true;
    programs.artcraft.enable = true;
    services.speechd.enable = false;
    programs.nm-applet.indicator = lib.mkForce true;
  };
}
