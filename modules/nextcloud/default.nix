{
  config,
  lib,
  pkgs-stable,
  pkgs-unstable,
  pkgs,
  hostSettings,
  ...
}:
let
  cfg = config.nextcloud;
  serviceCfg = config.services.nextcloud;
  # Share the channel enum and package-set selection logic with other modules.
  packageChannel = import ../../lib/packageChannel.nix {
    inherit
      lib
      pkgs-stable
      pkgs-unstable
      hostSettings
      ;
  };
  # Select the channel explicitly chosen here, or fall back to the host default.
  packageSet = packageChannel.forChannel cfg.packageChannel;
  initialUserType = lib.types.submodule {
    options = {
      username = lib.mkOption {
        type = lib.types.str;
        description = "Nextcloud account name.";
      };
      displayName = lib.mkOption {
        type = lib.types.str;
        description = "Display name for the Nextcloud account.";
      };
      email = lib.mkOption {
        type = lib.types.str;
        description = "Email address for the Nextcloud account.";
      };
      groups = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "users" ];
        description = "Exact Nextcloud group membership to maintain for the account.";
      };
    };
  };
  createInitialUsersScript =
    occ:
    lib.concatMapStringsSep "\n" (
      user:
      let
        groups = lib.unique user.groups;
        userAddArgs = [
          "--display-name ${lib.escapeShellArg user.displayName}"
        ]
        ++ map (group: "--group ${lib.escapeShellArg group}") groups
        ++ [
          "--generate-password"
          "--email ${lib.escapeShellArg user.email}"
          (lib.escapeShellArg user.username)
        ];
      in
      ''
        if ! ${occ}/bin/nextcloud-occ user:info ${lib.escapeShellArg user.username} >/dev/null 2>&1; then
          ${occ}/bin/nextcloud-occ user:add ${lib.concatStringsSep " \\\n          " userAddArgs}
        fi
        ${occ}/bin/nextcloud-occ user:setting ${lib.escapeShellArg user.username} settings email ${lib.escapeShellArg user.email}

        currentGroups="$(${occ}/bin/nextcloud-occ group:list --output=json | ${pkgs.jq}/bin/jq -r --arg user ${lib.escapeShellArg user.username} 'to_entries[] | select(.value | index($user)) | .key')"
        desiredGroups=( ${lib.concatMapStringsSep " " lib.escapeShellArg groups} )

        while IFS= read -r group; do
          [ -n "$group" ] || continue
          keepGroup=false
          for desiredGroup in "''${desiredGroups[@]}"; do
            if [ "$group" = "$desiredGroup" ]; then
              keepGroup=true
              break
            fi
          done
          if [ "$keepGroup" = false ]; then
            ${occ}/bin/nextcloud-occ group:removeuser "$group" ${lib.escapeShellArg user.username}
          fi
        done <<< "$currentGroups"

        for group in "''${desiredGroups[@]}"; do
          if ! ${occ}/bin/nextcloud-occ group:info "$group" >/dev/null 2>&1; then
            ${occ}/bin/nextcloud-occ group:add "$group"
          fi
          if ! printf '%s\\n' "$currentGroups" | ${pkgs.gnugrep}/bin/grep -Fxq -- "$group"; then
            ${occ}/bin/nextcloud-occ group:adduser "$group" ${lib.escapeShellArg user.username}
          fi
        done
      ''
    ) cfg.initialUsers;
  # Normalize a configured mount path so URLs and nginx locations use one form.
  nextcloudWebroot =
    if cfg.contextPath == "/" then
      ""
    else
      "/${
        lib.concatStringsSep "/" (lib.filter (part: part != "") (lib.splitString "/" cfg.contextPath))
      }";
  nextcloudLocationPrefix = if nextcloudWebroot == "" then "/" else "${nextcloudWebroot}/";
in
with lib;
{

  options = {
    nextcloud = {
      nextcloudHostName = mkOption {
        type = types.str;
        default = "";
        description = "Public hostname for nextcloud nginx";
      };
      collaboraHostName = mkOption {
        type = types.str;
        default = "";
        description = "Public hostname for collabora nginx";
      };
      initialUsers = mkOption {
        type = types.listOf initialUserType;
        default = [
          {
            username = "admin";
            displayName = "Admin";
            email = "marcus.lovgren@proton.me";
            groups = [
              "admin"
              "users"
            ];
          }
          {
            username = "marcus";
            displayName = "Marcus Lövgren";
            email = "marcus.lovgren@proton.me";
            groups = [
              "admin"
              "users"
            ];
          }
          {
            username = "andreas";
            displayName = "Andreas Lövgren";
            email = "marcus.lovgren@proton.me";
          }
          {
            username = "gerd";
            displayName = "Gerd Lövgren";
            email = "marcus.lovgren@proton.me";
          }
        ];
        description = "Nextcloud accounts to create if missing; email and group memberships are synchronized at startup.";
      };
      contextPath = mkOption {
        type = types.str;
        default = "/";
        description = "URL path where Nextcloud is served; use / for the domain root.";
      };
      # "default" follows this host's defaultPkgChannel; stable/unstable override it.
      packageChannel = mkOption {
        type = packageChannel.type;
        default = "default";
        description = "Nixpkgs channel to use for the Nextcloud server and its apps.";
      };
    };
  };

  config = mkIf serviceCfg.enable {
    assertions = [
      {
        assertion = (cfg.nextcloudHostName != "" && cfg.collaboraHostName != "");
        message = "nextcloud.nextcloudHostName and nextcloud.collaboraHostName must both be set when Nextcloud is enabled.";
      }
      {
        assertion =
          cfg.contextPath == "/" || builtins.match "^(/[A-Za-z0-9_-]+)+/?$" cfg.contextPath != null;
        message = "nextcloud.contextPath must be / or a slash-prefixed path containing only letters, numbers, _ and -.";
      }
      {
        assertion =
          let
            usernames = map (user: user.username) cfg.initialUsers;
          in
          builtins.length usernames == builtins.length (lib.unique usernames);
        message = "nextcloud.initialUsers must not contain duplicate usernames.";
      }
      {
        assertion = lib.all (
          user: user.username != "" && user.displayName != "" && user.email != ""
        ) cfg.initialUsers;
        message = "Each nextcloud.initialUsers entry must set username, displayName, and email.";
      }
    ];

    # Secrets needed by this service — declared here so they are only
    # decrypted on hosts that actually run nextcloud.
    sops.secrets."nextcloud-admin-pass" = { };
    sops.secrets."nextcloud-secrets" = { };
    sops.secrets."nextcloud-whiteboard-secret" = { };

    sops.templates.nextcloud-whiteboard-env = {
      content = ''
        JWT_SECRET_KEY=${config.sops.placeholder."nextcloud-whiteboard-secret"}
      '';
    };

    networking.firewall.allowedTCPPorts = [
      80
      443
    ]; # nginx; Collabora is reached through nginx on loopback

    #Nextcloud dependencies
    environment.systemPackages = with packageSet; [
      chromium # dependency for whiteboard
      corefonts # dependency for office
      ffmpeg
      nodejs
      util-linux
      vips
      procps
      which
      exiftool
      perl
    ];

    #Setup services
    services = {
      mysql.settings.mysqld = {
        innodb_buffer_pool_size = "2G";
      };
      ddclient.domains = [
        "${cfg.nextcloudHostName}"
        "${cfg.collaboraHostName}"
      ];

      #requires setting up administration->security->antivirus to clamad daemon (socket), socket=/run/clamav/clamd.ctl in nextcloud
      clamav = {
        #    scanner.enable = true;
        #    updater.enable = true;
        daemon.enable = true;
      };

      ##########################
      # Setup Nextcloud
      ##########################

      nginx.enable = true;

      # nginx
      nginx.virtualHosts.${config.services.nextcloud.hostName} = {
        forceSSL = true;
        enableACME = true;

        extraConfig = ''
          allow 192.168.0.0/24;
          allow 100.64.0.0/10;
          allow 127.0.0.1;
          deny all;
        '';

        #proxy whiteboard subdir to whiteboard server on port 3002
        locations = {
          # Keep Nginx's generated PHP regex locations from intercepting this proxy path.
          "^~ ${nextcloudLocationPrefix}whiteboard/" = {
            extraConfig = ''
              proxy_pass http://localhost:3002/;
              proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
              proxy_set_header Host $host;
              proxy_http_version 1.1;
              proxy_set_header Upgrade $http_upgrade;
              proxy_set_header Connection "upgrade";
            '';
          };
        }
        // (lib.optionalAttrs (nextcloudWebroot != "") {
          # Nextcloud's NixOS nginx configuration serves from /. Rewrite the
          # configured URL prefix away before passing requests to that location.
          "= ${nextcloudWebroot}".return = "308 ${nextcloudLocationPrefix}$is_args$args";
          "^~ ${nextcloudLocationPrefix}".extraConfig = ''
            rewrite ^${nextcloudLocationPrefix}(.*)$ /$1 last;
          '';
        });
      };

      #enable and configure service
      nextcloud = {
        #mail_smtppassword
        secretFile = config.sops.secrets."nextcloud-secrets".path;
        #choose package
        package = packageSet.nextcloud35;
        #install apps. nonexistent apps are:
        #printer files_antivirus previewgenerator whiteboard
        #check available apps in nix repl: nixosConfigurations.nixosTranfor.config.services.nextcloud.package.packages.apps
        extraApps = with config.services.nextcloud.package.packages.apps; {
          inherit
            richdocuments
            news
            #contacts
            calendar
            tasks
            cookbook
            mail
            bookmarks
            #memories
            music
            ;
        };
        extraAppsEnable = true;
        https = true;
        hostName = "${cfg.nextcloudHostName}";
        #use redis for caching
        configureRedis = true;
        database.createLocally = true;
        datadir = "/var/lib/nextcloud";
        settings = {
          maintenance_window_start = 100;
          default_phone_region = "SE";
          appstoreenabled = true;
          overwriteprotocol = "https";
          overwritehost = "${cfg.nextcloudHostName}";
          overwritewebroot = nextcloudWebroot;
          "overwrite.cli.url" = "https://${cfg.nextcloudHostName}${nextcloudWebroot}";
          mail_domain = "gmail.com";
          mail_from_address = "marcuslvgrn";
          mail_smtphost = "smtp.gmail.com";
          mail_smtpport = 465;
          mail_smtpname = "marcuslvgrn@gmail.com";
          mail_smtpsecure = "ssl";
          mail_smtpauth = true;
          log_type = "file";
          loglevel = 2;
          logfile = "/var/lib/nextcloud/nextcloud.log";
          trashbin_retention_obligation = "auto, 7";
        };

        #address warning in GUI
        phpOptions = {
          "opcache.interned_strings_buffer" = "23";
          "session.upload_progress.enabled" = "Off";
        };

        #enable caching
        caching.redis = true;

        #configure settings
        config = {
          # Explicit database config
          dbtype = "mysql";
          # To create an adminuser after installation, use nexcloud-occ user:add <username> and nextcloud-occ group:adduser admin <username>
        };
      };
      ##########################
      # Setup collabora for nextcloud office
      ##########################

      #nginx
      nginx.virtualHosts."${cfg.collaboraHostName}" = {
        enableACME = true;
        forceSSL = true;

        extraConfig = ''
          allow 192.168.0.0/24;
          allow 100.64.0.0/10;
          deny all;
        '';

        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString config.services.collabora-online.port}";
          proxyWebsockets = true; # collabora uses websockets
        };
      };
      #enable service
      collabora-online = {
        enable = true;
        port = 9980; # default
        settings = {
          # Rely on reverse proxy for SSL
          ssl = {
            enable = false;
            termination = true;
          };

          # Listen on loopback interface only, and accept requests from localhost
          net = {
            listen = "loopback";
            proto = "IPv4";
            post_allow.host = [ "127.0.0.1" ];
          };

          # Restrict loading documents from WOPI Host
          storage.wopi = {
            "@allow" = true;
            host = [ "${cfg.nextcloudHostName}" ];
          };

          # Set FQDN of server
          server_name = "${cfg.collaboraHostName}";
        };
      };

      #enable whiteboard server
      nextcloud-whiteboard-server = {
        enable = true;
        #this is a template containing a env variable JWT_SECRET_KEY set to whiteboard secret from
        #nextcloud-whiteboard-secret, which is used below to set the secret in nextcloud
        secrets = [ config.sops.templates."nextcloud-whiteboard-env".path ];
        settings = {
          NEXTCLOUD_URL = "https://${cfg.nextcloudHostName}${nextcloudWebroot}";
          CHROME_EXECUTABLE_PATH = "/run/current-system/sw/bin/chromium";
        };
      };
    };

    #for correct allow list
    networking.hosts = {
      "127.0.0.1" = [
        "${cfg.nextcloudHostName}"
        "${cfg.collaboraHostName}"
      ];
    };
    systemd.services.nextcloud-cron.path = [
      pkgs.perl
    ];
    services.phpfpm.pools.nextcloud.phpEnv.PATH =
      lib.mkForce "${pkgs.perl}/bin:/run/wrappers/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin:/usr/bin:/bin";
    systemd.settings.Manager.DefaultEnvironment = "PATH=${config.systemd.managerEnvironment.PATH}:/run/current-system/sw/bin";
    systemd.services.phpfpm-nextcloud.path = [
      pkgs.perl
    ];
    #setup whiteboard correctly in nextcloud
    systemd.services.nextcloud-config-collabora =
      let
        inherit (config.services.nextcloud) occ;

        wopi_url = "http://127.0.0.1:${toString config.services.collabora-online.port}";
        public_wopi_url = "https://${cfg.collaboraHostName}";
        wopi_allowlist = lib.concatStringsSep "," [ "127.0.0.1" ];
      in
      {
        wantedBy = [ "multi-user.target" ];
        after = [
          "nextcloud-setup.service"
          "coolwsd.service"
        ];
        requires = [ "coolwsd.service" ];
        script = ''
          JWT_SECRET="$(cat ${config.sops.secrets."nextcloud-whiteboard-secret".path})"
          ${occ}/bin/nextcloud-occ config:app:set richdocuments wopi_url --value ${lib.escapeShellArg wopi_url}
          ${occ}/bin/nextcloud-occ config:app:set richdocuments public_wopi_url --value ${lib.escapeShellArg public_wopi_url}
          ${occ}/bin/nextcloud-occ config:app:set richdocuments wopi_allowlist --value ${lib.escapeShellArg wopi_allowlist}
          ${occ}/bin/nextcloud-occ richdocuments:setup
          ${occ}/bin/nextcloud-occ config:app:set whiteboard collabBackendUrl --value "https://${cfg.nextcloudHostName}${nextcloudLocationPrefix}whiteboard"
          ${occ}/bin/nextcloud-occ config:app:set whiteboard jwt_secret_key --value "$JWT_SECRET"
        '';
        serviceConfig = {
          Type = "oneshot";
        };
      };

    systemd.services.nextcloud-create-users =
      let
        inherit (config.services.nextcloud) occ;
      in
      {
        wantedBy = [ "multi-user.target" ];
        after = [ "nextcloud-setup.service" ];
        requires = [ "nextcloud-setup.service" ];
        script = createInitialUsersScript occ;
        serviceConfig = {
          Type = "oneshot";
        };
      };

    systemd.services.nextcloud-settings =
      let
        inherit (config.services.nextcloud) occ;
      in
      {
        wantedBy = [ "multi-user.target" ];
        after = [ "nextcloud-setup.service" ];
        requires = [ "nextcloud-setup.service" ];
        script = ''
          ${occ}/bin/nextcloud-occ config:app:set files_antivirus av_mode --value "socket"
          ${occ}/bin/nextcloud-occ config:app:set files_antivirus av_socket --value "/run/clamav/clamd.ctl"
          ${occ}/bin/nextcloud-occ app:enable assistant
        '';
        serviceConfig = {
          Type = "oneshot";
        };
      };
  };
}
