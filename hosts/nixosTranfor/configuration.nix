{
  pkgs,
  ...
}:

{

  imports = [
    ./hw.nix
  ];

  home-manager.users.lovgren.home.shellAliases = {
    tailscale-up = "tailscale up --accept-routes --advertise-exit-node --advertise-routes=192.168.0.0/24 --login-server=https://mlheadscale.dynv6.net --operator=lovgren --ssh";
  };
  services.printing.enable = true;

  ai-tools.cli.enable = true;

  programs.wakezilla.server.enable = true;

  airsonic = {
    hostName = "mlairsonic.dynv6.net";
  };
  nextcloud = {
    nextcloudHostName = "mlnextcloud.dynv6.net";
    collaboraHostName = "mlcollabora.dynv6.net";
  };
  #enables proxy to external hosts
  nginxExternal = {
    enable = true;
    # Reverse proxy entries for LAN devices exposed via dynv6.
    # Keys are public hostnames, values are the internal backend targets.
    proxyHosts = {
      #"mlmodem.dynv6.net" = {
      #  target = "http://192.168.0.1";
      #  recommendedProxySettings = false;
      #  recommendedTlsSettings = true;
      #};
      #"modem.local" = {
      #  target = "http://192.168.0.1";
      #  recommendedProxySettings = false;
      #  enableACME = false;
      #  forceSSL = false;
      #  updateDdclient = false;
      #  # allow only from LAN or from tailscale
      #  extraConfig = ''
      #    allow 192.168.0.0/24;
      #    allow 100.64.0.0/10;
      #    allow fd7a:115c:a1e0::/48;
      #    deny all;
      #  '';
      #};
      "mlrouter.dynv6.net" = {
        target = "https://192.168.0.2:8443";

        enableACME = true;
        forceSSL = true;

        allowedIPs = [
          "100.64.0.0/10"
          "192.168.0.0/24"
        ];

        recommendedProxySettings = true;
        recommendedTlsSettings = false;

        extraConfig = ''
          proxy_ssl_verify off;

          proxy_set_header Upgrade $http_upgrade;
          proxy_set_header Connection "upgrade";
        '';
      };
      "mllinksys.dynv6.net" = {
        target = "http://192.168.0.3:80";

        enableACME = true;
        forceSSL = true;

        allowedIPs = [
          "100.64.0.0/10"
          "192.168.0.0/24"
        ];

        recommendedProxySettings = true;
        recommendedTlsSettings = true;
        proxyWebsockets = true;

        extraConfig = ''
          proxy_ssl_verify off;

          proxy_set_header Upgrade $http_upgrade;
          proxy_set_header Connection "upgrade";
        '';
      };
      "mlproxmox.dynv6.net" = {
        target = "https://192.168.0.10:8006";

        enableACME = true;
        forceSSL = true;

        allowedIPs = [
          "100.64.0.0/10"
          "192.168.0.0/24"
        ];

        recommendedProxySettings = true;
        recommendedTlsSettings = true;
        proxyWebsockets = true;

        extraConfig = ''
          proxy_ssl_verify off;
          proxy_buffering off;
          client_max_body_size 0;
          proxy_connect_timeout 3600s;
          proxy_read_timeout 3600s;
          proxy_send_timeout 3600s;
          send_timeout 3600s;
        '';
      };
    };
    # Additional domains to keep updated in ddclient but not proxied here
    # (they are handled by their own services on this host).
    extraDdclientDomains = [
      "mldrupal.dynv6.net"
      "mlgeegnomer.dynv6.net"
      "mlplex.dynv6.net"
      "mlportainer.dynv6.net"
      "mlrustdesk.dynv6.net"
      "mlsynology.dynv6.net"
      "mlwebmin.dynv6.net"
      "mlrouter.dynv6.net"
      "mllinksys.dynv6.net"
      "mlproxmox.dynv6.net"
    ];
  };
  passbolt = {
    #      enable = true;
    hostName = "mlpassbolt.dynv6.net";
    adminFirstName = "Marcus";
    adminLastName = "Lövgren";
    adminEmail = "marcus.lovgren@proton.me";
  };
  technitium = {
    hostName = "mltechnitium.dynv6.net";
  };
  vaultwarden = {
    hostName = "mlvaultwarden.dynv6.net";
  };

  nixpkgs.overlays = [
  ];

  services = {
    navidrome.enable = true;
    cron = {
      enable = true;
      #systemCronJobs = [
      #  "0 1 * * *   root      /run/current-system/sw/bin/rtcwake -m off -s 21600 >> /root/cron.log 2>&1"
      #];
    };
    ddclient.enable = true;
    iperf3.enable = true;
    logrotate.enable = true;
    nextcloud.enable = true;
    pixiecore.enable = true;
    samba.enable = true;
    technitium-dns-server.enable = true;
    vaultwarden.enable = true;
    tailscale = {
      enable = true;
      useRoutingFeatures = "server";
    };
    headscale = {
      enable = true;
      UI-managed = false;
    };
    harmonia.cache.enable = true;
    authentik.enable = true;
  };

  virtualisation.docker = {
    enable = true;
    storageDriver = "btrfs";
  };

  #Packages only installed on this host
  environment.systemPackages = (
    with pkgs;
    [
      compose2nix # Generate a NixOS config from a Docker Compose project
      docker-compose
      mariadb
      util-linux # Set of system utilities for Linux
      ethtool # Utility for controlling network drivers and hardware
      net-tools # Set of tools for controlling the network subsystem in Linux
      cups
      codex
    ]
  )
  #      ++ (with pkgs-stable; [])
  #      ++ (with pkgs-unstable; [])
  # Uncomment either block above to pin specific packages to stable or unstable
  # regardless of the host's defaultPkgChannel setting (see technitium for an example).
  ;
}
