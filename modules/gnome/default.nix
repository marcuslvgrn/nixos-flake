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
  # Workspace Bar generates CSS at runtime. Keep it outside the read-only Nix store.
  workspaceBar = packageSet.gnomeExtensions.workspace-bar.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      patch --batch "$out/share/gnome-shell/extensions/workspace-bar@jguece/extension.js" <<'PATCH'
      --- extension.js
      +++ extension.js
      @@ -1,6 +1,8 @@
       import * as Main from "resource:///org/gnome/shell/ui/main.js";
       import { Extension } from "resource:///org/gnome/shell/extensions/extension.js";
       import Gio from "gi://Gio";
      +import GLib from "gi://GLib";
      +import St from "gi://St";

       import WorkspaceBar from "./workspaceBar.js";

      @@ -236,7 +238,16 @@
               this._settings = this.getSettings();
               this._ifaceSettings = new Gio.Settings({ schema_id: 'org.gnome.desktop.interface' });
               this._mutterSettings = new Gio.Settings({ schema_id: 'org.gnome.mutter' });
      +        this._themeContext = St.ThemeContext.get_for_stage(global.stage);
      +        this._cssFile = Gio.File.new_for_path(GLib.build_filenamev([
      +            GLib.get_user_runtime_dir(), 'workspace-bar-generated.css',
      +        ]));
      +        this._cssTheme = null;
               this._generateAndApplyCSS();
      +        this._themeChangedId = this._themeContext.connect('changed', () => {
      +            if (this._themeContext.get_theme() !== this._cssTheme)
      +                this._loadGeneratedCSS();
      +        });
               this._workspaceBar = new WorkspaceBar(this);

               // Hide native workspace indicator (Activities button with dots)
      @@ -293,6 +304,17 @@
           }

           disable() {
      +        this._themeContext.disconnect(this._themeChangedId);
      +        this._cssTheme?.unload_stylesheet(this._cssFile);
      +        this._cssTheme = null;
      +        try {
      +            this._cssFile.delete(null);
      +        } catch (error) {
      +            if (!error.matches(Gio.IOErrorEnum, Gio.IOErrorEnum.NOT_FOUND))
      +                console.error(error);
      +        }
      +        this._cssFile = null;
      +        this._themeContext = null;
               for (let id of this._settingsIds) this._settings.disconnect(id);
               this._settingsIds = null;

      @@ -406,8 +428,13 @@
           _generateAndApplyCSS() {
               let p = this.getPreset();
               let css = _buildCSS(p, this._getAccentColor(), this.getShowIconsBackground());
      -        let file = this.dir.get_child('stylesheet.css');
      -        file.replace_contents(new TextEncoder().encode(css), null, false, Gio.FileCreateFlags.REPLACE_DESTINATION, null);
      -        Main.loadTheme();
      +        this._cssTheme?.unload_stylesheet(this._cssFile);
      +        this._cssFile.replace_contents(new TextEncoder().encode(css), null, false, Gio.FileCreateFlags.REPLACE_DESTINATION, null);
      +        this._loadGeneratedCSS();
      +    }
      +
      +    _loadGeneratedCSS() {
      +        this._cssTheme = this._themeContext.get_theme();
      +        this._cssTheme.load_stylesheet(this._cssFile);
           }
       }
      PATCH
    '';
  });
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
        gnomeExtensions.no-overview
        gnomeExtensions.disable-unredirect
        gnomeExtensions.deja-window
        workspaceBar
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
          dconf = lib.mkIf config.services.desktopManager.gnome.enable {
            enable = true;
            settings = {
              "org/gnome/shell" = {
                disable-user-extensions = false;
                enabled-extensions = with packageSet.gnomeExtensions; [
                  # dock always visible
                  dash-to-dock.extensionUuid
                  # show status of apps in the top bar
                  appindicator.extensionUuid
                  # hide the top bar
                  hide-top-bar.extensionUuid
                  # customize the power menu
                  power-off-options.extensionUuid
                  # do not show overview at login
                  no-overview.extensionUuid
                  # make top bar and dash dock appear correctly
                  disable-unredirect.extensionUuid
                  # move windows to predefined locations
                  deja-window.extensionUuid
                  # show workspaces in the top bar
                  workspace-bar.extensionUuid
                ];
                always-show-log-out = true;
                favorite-apps = [
                  "firefox.desktop"
                  "org.gnome.Console.desktop"
                  "org.gnome.Nautilus.desktop"
                  "proton.vpn.app.gtk.desktop"
                  "spotify.desktop"
                  "org.gnome.Calendar.desktop"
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

              "org/gnome/mutter".dynamic-workspaces = true;

              "org/gnome/desktop/wm/preferences" = {
                button-layout = "appmenu:minimize,maximize,close";
              };

              "org/gnome/shell/extensions/dash-to-dock".hot-keys = false;

              "org/gnome/shell/extensions/workspace-bar".hide-empty-last-workspace = true;

              "org/gnome/shell/keybindings" = lib.genAttrs (map (n: "switch-to-application-${toString n}") (
                lib.range 1 9
              )) (_: [ ]);

              "org/gnome/desktop/wm/keybindings" =
                let
                  keyFor = n: if n == 10 then "0" else toString n;
                  workspaces = lib.range 1 10;
                in
                lib.listToAttrs (
                  map (n: lib.nameValuePair "switch-to-workspace-${toString n}" [ "<Super>${keyFor n}" ]) (lib.range 1 9)
                  ++ map (
                    n: lib.nameValuePair "move-to-workspace-${toString n}" [ "<Super><Shift>${keyFor n}" ]
                  ) workspaces
                )
                // {
                  switch-to-workspace-10 = [ ];
                  close = [ "<Super>w" "<Alt>F4" ];
                  switch-to-workspace-last = [ "<Super>0" ];
                  switch-to-workspace-right = [
                    "<Super>Tab"
                    "<Super>Page_Down"
                    "<Super>KP_Next"
                    "<Super><Alt>Right"
                    "<Control><Alt>Right"
                  ];
                  switch-to-workspace-left = [
                    "<Shift><Super>Tab"
                    "<Super>Page_Up"
                    "<Super>KP_Prior"
                    "<Super><Alt>Left"
                    "<Control><Alt>Left"
                  ];
                  # Keep the application switcher on Alt+Tab.
                  switch-applications = [ "<Alt>Tab" ];
                  switch-applications-backward = [ "<Shift><Alt>Tab" ];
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
