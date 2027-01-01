
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.technitium;
  serviceCfg = config.services.technitium-dns-server;

  splitHorizonScript = pkgs.writeText
    "configure-technitium-split-horizon.py"
    ''
      import json
      import time
      import urllib.request
      import urllib.parse
      import urllib.error

      BASE = "http://127.0.0.1:5380/api/apps/"
      TOKEN_FILE = "/run/secrets/technitium-api-token"

      APP_NAME = "Split Horizon"
      APP_VERSION = "11.0"
      APP_URL = "https://download.technitium.com/dns/apps/SplitHorizonApp-v11.zip"

      CONFIG = {
          "appPreference": 40,
          "networks": {},
          "enableAddressTranslation": True,
          "domainGroupMap": {},
          "networkGroupMap": {
              "192.168.0.0/24": "home"
          },
          "groups": [
              {
                  "name": "home",
                  "enabled": True,
                  "translateReverseLookups": False,
                  "externalToInternalTranslation": {
                      "100.64.0.7/32": "192.168.0.6/32"
                  }
              }
          ]
      }

      with open(TOKEN_FILE) as f:
          TOKEN = f.read().strip()

      def api(path, params=None, method="GET"):
          url = BASE + path

          headers = {
              "Authorization": "Bearer " + TOKEN
          }

          if method == "POST":
              data = urllib.parse.urlencode(params).encode()
              headers["Content-Type"] = "application/x-www-form-urlencoded"
              request = urllib.request.Request(
                  url, data=data, headers=headers
              )
          else:
              if params:
                  url += "?" + urllib.parse.urlencode(params)
              request = urllib.request.Request(url, headers=headers)

          with urllib.request.urlopen(request, timeout=30) as response:
              result = json.load(response)

          if result.get("status") != "ok":
              raise RuntimeError(
                  "Technitium API error: " + json.dumps(result)
              )

          return result.get("response", {})

      # Wait for Technitium's web API to become available.
      for attempt in range(30):
          try:
              store = api("listStoreApps")
              break
          except urllib.error.URLError:
              if attempt == 29:
                  raise
              time.sleep(2)

      apps = store.get("storeApps", [])

      app = next(
          (item for item in apps if item.get("name") == APP_NAME),
          None
      )

      if app is None:
          raise RuntimeError("Split Horizon not found in App Store")

      installed = app.get("installed", False)
      installed_version = app.get("installedVersion")

      if not installed:
          print("Installing Split Horizon " + APP_VERSION)
          api("downloadAndInstall", {
              "name": APP_NAME,
              "url": APP_URL
          })

      elif installed_version != APP_VERSION:
          print("Updating Split Horizon to " + APP_VERSION)
          api("downloadAndUpdate", {
              "name": APP_NAME,
              "url": APP_URL
          })

      else:
          print("Split Horizon " + APP_VERSION + " already installed")

      # Apply the declarative configuration.
      api(
          "config/set",
          {
              "name": APP_NAME,
              "config": json.dumps(CONFIG)
          },
          method="POST"
      )

      print("Split Horizon configuration applied successfully")
    '';

in
{
  options.technitium = {
    hostName = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Public hostname for nginx";
    };

    contextPath = lib.mkOption {
      type = lib.types.str;
      default = "/";
      description = "Context path for nginx";
    };
  };

  config = lib.mkIf serviceCfg.enable {
    assertions = [
      {
        assertion = cfg.hostName != "";
        message = "Set technitium.hostName when services.technitium-dns-server.enable is true.";
      }
    ];

    # SOPS API token
    sops.secrets.technitium-api-token = {
      owner = "technitium";
      group = "technitium";
      mode = "0400";
    };

    networking.firewall.allowedUDPPorts = [
      53
      67
    ];

    # Technitium service
    systemd.services.technitium-dns-server = {
      environment.DNS_SERVER_WEB_SERVICE_LOCAL_ADDRESSES =
        "127.0.0.1,192.168.0.6";

      serviceConfig = {
        DynamicUser = lib.mkForce false;
        User = "technitium";
        Group = "technitium";
        StateDirectory = "technitium-dns-server";
        ReadWritePaths = [ "/var/lib/technitium-dns-server" ];
      };
    };

    users.users.technitium = {
      isSystemUser = true;
      group = "technitium";
      home = "/var/lib/technitium-dns-server";
    };

    users.groups.technitium = { };

    # Install and configure Split Horizon automatically.
    systemd.services.technitium-split-horizon = {
      description = "Install and configure Technitium Split Horizon";

      wantedBy = [ "multi-user.target" ];
      requires = [ "technitium-dns-server.service" ];
      after = [ "technitium-dns-server.service" ];

      serviceConfig = {
        Type = "oneshot";
        User = "technitium";
        Group = "technitium";
        ExecStart = "${pkgs.python3}/bin/python3 ${splitHorizonScript}";
      };
    };

    services = {
      ddclient.domains = [
        cfg.hostName
      ];

      technitium-dns-server = {
        openFirewall = true;
        firewallTCPPorts = [
          53
          5380
        ];
        package = pkgs.technitium-dns-server;
      };

      nginx = {
        enable = true;

        virtualHosts.${cfg.hostName} = {
          forceSSL = true;
          enableACME = true;

          extraConfig = ''
            allow 100.64.0.0/10;
            allow 127.0.0.1;
            allow 192.168.0.0/24;
            deny all;
          '';

          locations."${cfg.contextPath}" = {
            proxyPass = "http://127.0.0.1:5380";
          };
        };
      };
    };
  };
}

