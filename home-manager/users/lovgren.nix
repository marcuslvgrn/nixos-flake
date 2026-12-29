{
  lib,
  nixosConfig,
  pkgs,
  ...
}:
{
  imports = [ ];

  config = {
    xdg.configFile = lib.mkIf (nixosConfig.services.tailscale.enable && nixosConfig.desktopEnvironment.enable) {
      "autostart/tailscale-systray.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Tailscale Systray
        Exec=${pkgs.tailscale}/bin/tailscale systray
        Terminal=false
        NoDisplay=true
      '';
    };

    programs.firefox = lib.mkIf nixosConfig.programs.firefox.enable {
      enable = true;
      configPath = ".mozilla/firefox";

      policies = {
        DisableFirefoxAccounts = true;
        DisableSync = true;
      };

      profiles.default = {
        name = "default";
        isDefault = true;
        search = {
          force = true;
          default = "ddg";
        };
        extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
          ublock-origin
          bitwarden
          i-dont-care-about-cookies
          istilldontcareaboutcookies
          duckduckgo-privacy-essentials
          floccus
          proton-pass
          enhanced-h264ify
        ];
        settings = {
          "intl.locale.requested" = "sv-SE,en-US";
          "browser.startup.page" = 3;
          "browser.sessionstore.resume_from_crash" = true;
          "extensions.install.requireBuiltInCerts" = false;
          "extensions.autoDisableScopes" = 0;
          "browser.translations.neverTranslateLanguages" = "en,en-US,en-GB";
          "signon.rememberSignons" = false;
          "datareporting.healthreport.uploadEnabled" = false;
          "datareporting.policy.dataSubmissionEnabled" = false;
          "extensions.pocket.enabled" = false;
          "toolkit.telemetry.enabled" = false;
          "toolkit.telemetry.unified" = false;
        };
      };

    };

    systemd.user.services.firefox-autostart = lib.mkIf (
      nixosConfig.programs.firefox.enable && nixosConfig.startFirefoxAtLogin
    ) {
      Unit = {
        Description = "Start Firefox at login";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };

      Service = {
        Type = "oneshot";
        # Skip autostart if this user already has a Firefox process.
        ExecCondition = "${pkgs.writeShellScript "firefox-not-running" ''
          ! ${pkgs.procps}/bin/pgrep -u "$(${pkgs.coreutils}/bin/id -u)" -x 'firefox|firefox-bin|[.]firefox-wrappe' >/dev/null
        ''}";
        ExecStart = "${pkgs.firefox}/bin/firefox";
      };

      Install.WantedBy = [ "graphical-session.target" ];
    };

    dconf.settings = lib.mkIf nixosConfig.services.desktopManager.gnome.enable {
      "org/gnome/shell".favorite-apps = [
        "firefox.desktop"
        "org.gnome.Console.desktop"
        "org.gnome.Nautilus.desktop"
        "org.gnome.Calendar.desktop"
      ]
        ++ lib.optionals nixosConfig.kodi.enable [ "kodi.desktop" ]
        ++ lib.optionals nixosConfig.protonVpn.enable [ "proton.vpn.app.gtk.desktop" ]
        ++ lib.optionals nixosConfig.spotify.enable [ "spotify.desktop" ]
        ++ lib.optionals nixosConfig.ai-tools.gui.enable [ "chatgpt.desktop" ]
        ++ lib.optionals nixosConfig.shutdownApp.enable [ "shutdown-computer.desktop" ]
        ++ [ "org.gnome.Settings.desktop" ];
    };
  };

  #  nixpkgs = {
  #    # You can add overlays here
  #    overlays = [
  #      # If you want to use overlays exported from other flakes:
  #      # neovim-nightly-overlay.overlays.default
  #
  #      # Or define it inline, for example:
  #      # (final: prev: {
  #      #   hi = final.hello.overrideAttrs (oldAttrs: {
  #      #     patches = [ ./change-hello-to-hi.patch ];
  #      #   });
  #      # })
  #    ];
  #    # Configure your nixpkgs instance
  #    config = {
  #      # Disable if you don't want unfree packages
  #      allowUnfree = true;
  #      # Workaround for https://github.com/nix-community/home-manager/issues/2942
  #      allowUnfreePredicate = _: true;
  #    };
  #  };

  # Add stuff for your user as you see fit:
  # programs.neovim.enable = true;
  # home.packages = with pkgs; [ steam ];

  # Nicely reload system units when changing configs
  #  systemd.user.startServices = "sd-switch";
  #
}
