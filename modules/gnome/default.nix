{
  config,
  lib,
  pkgs-stable,
  pkgs-unstable,
  hostSettings,
  ...
}:
let
  cfg = config.gnome;
  packageChannel = import ../../lib/packageChannel.nix {
    inherit
      lib
      pkgs-stable
      pkgs-unstable
      hostSettings
      ;
  };
  packageSet = packageChannel.forChannel cfg.packageChannel;
  userData = import ../../common/users/userData.nix;
in
{
  # Selects the channel for GNOME packages and extensions as a group.
  options.gnome.packageChannel = lib.mkOption {
    type = packageChannel.type;
    default = "default";
    description = "Nixpkgs channel to use for GNOME packages and extensions.";
  };

  config = lib.mkIf config.services.desktopManager.gnome.enable {
    desktopEnvironment.enable = true;
    # GNOME has its own NetworkManager indicator. Keep nm-applet available in
    # other sessions such as XFCE, but don't start its duplicate tray icon in
    # GNOME.
    systemd.user.services = {
      nm-applet.unitConfig.ConditionEnvironment = "!XDG_CURRENT_DESKTOP=GNOME";
    };
    services = {
      gnome.gnome-browser-connector.enable = true;
      displayManager.gdm.enable = true;
      gnome.gnome-keyring.enable = true;
    };

    # Exclude some packages
    environment.gnome.excludePackages = (
      with packageSet;
      [
        atomix # puzzle game
        cheese # webcam tool
        epiphany # web browser
        geary # email reader
        gedit # text editor
        gnome-characters
        gnome-music
        gnome-terminal
        gnome-tour
        hitori # sudoku game
        iagno # go game
        tali # poker game
        totem # video player
        gnome-maps
        gnome-weather
        orca
        snapshot
        yelp
      ]
    );

    environment.systemPackages = (
      with packageSet;
      [
        gnomeExtensions.dash-to-dock
        gnomeExtensions.hide-top-bar
        gnomeExtensions.appindicator
        gnomeExtensions.power-off-options
        gnomeExtensions.wake-on-lan
        gnomeExtensions.no-overview
        gnomeExtensions.disable-unredirect
        gnomeExtensions.deja-window
        gnome-tweaks
        vlc
        gparted
        dconf2nix
        dconf-editor
        papers
        gsettings-desktop-schemas
      ]
    );

    home-manager.users =
      lib.genAttrs
        (
          # Apply gnome extension dconf settings to all normal users on gnome hosts.
          # This belongs here rather than hardcoding a username — a NixOS module
          # should not reference specific users directly.
          lib.filter (u: (userData.users.${u}.normalUser or false)) (config.userNames or [ ])
        )
        (username: {
          # Cinnamon enables Blueman system-wide. Limit its XDG autostart
          # entry to XFCE so GNOME's built-in Bluetooth menu is the only tray
          # indicator in GNOME sessions.
          xdg.configFile."autostart/blueman.desktop".text = ''
            [Desktop Entry]
            Type=Application
            Name=Blueman Applet
            Exec=blueman-applet
            Terminal=false
            NoDisplay=true
            OnlyShowIn=XFCE;
          '';
          dconf = {
            enable = true;
            settings = {
              "org/gnome/shell" = {
                disable-user-extensions = false;
                enabled-extensions = with packageSet.gnomeExtensions; [
                  dash-to-dock.extensionUuid
                  appindicator.extensionUuid
                  hide-top-bar.extensionUuid
                  power-off-options.extensionUuid
                  wake-on-lan.extensionUuid
                  no-overview.extensionUuid
                  disable-unredirect.extensionUuid
                  deja-window.extensionUuid
                ];
                always-show-log-out = true;
                favorite-apps = [
                  "org.gnome.Calendar.desktop"
                  "org.gnome.Nautilus.desktop"
                  "org.gnome.Console.desktop"
                  "firefox.desktop"
                  "spotify.desktop"
                  "proton.vpn.app.gtk.desktop"
                  "org.gnome.Settings.desktop"
                ]
                ++ config.extraFavoriteApps;
              };

              "org/gnome/desktop/input-sources" = {
                sources = [
                  (lib.gvariant.mkTuple [
                    "xkb"
                    "se"
                  ])
                ];
                xkb-options = [ ];
              };

              "org/gnome/desktop/interface" = {
                accent-color = "blue";
                color-scheme = "default";
                cursor-theme = "Adwaita";
                document-font-name = "Adwaita Sans 12";
                font-name = "Adwaita Sans 11";
                gtk-theme = "Adwaita";
                icon-theme = "Adwaita";
                monospace-font-name = "Adwaita Mono 11";
                scaling-factor = lib.gvariant.mkUint32 0;
                text-scaling-factor = 1.0;
                toolbar-icons-size = "large";
              };

              "org/gnome/desktop/wm/preferences" = {
                button-layout = "appmenu:minimize,maximize,close";
              };

              "org/gnome/settings-daemon/plugins/power" = {
                power-button-action = "ignore";
              };

              "org/gnome/Console" = {
                use-system-font = false;
                custom-font = "JetBrainsMono Nerd Font 12";
              };
            };
          };
        });
  };

}
