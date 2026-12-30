{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.technitium;
  serviceCfg = config.services.technitium-dns-server;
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

    networking.firewall.allowedUDPPorts = [
      53
      67
    ];
    #override the technitium service (disable the DynamicUser, it causes issues with write permissions)
    systemd.services.technitium-dns-server = {
      # Technitium reads this when creating its initial configuration.
      environment.DNS_SERVER_WEB_SERVICE_LOCAL_ADDRESSES = "127.0.0.1,192.168.0.6";
      serviceConfig = {
        DynamicUser = lib.mkForce false; # disable ephemeral user
        User = "technitium"; # use a stable system user
        Group = "technitium"; # set the group

        StateDirectory = "technitium-dns-server";

        # Optional: allow writes anywhere under WorkingDirectory
        ReadWritePaths = [ "/var/lib/technitium-dns-server" ];
      };
    };

    #create the system user
    users.users.technitium = {
      isSystemUser = true;
      group = "technitium";
      home = "/var/lib/technitium-dns-server";
    };

    #create the group (default options)
    users.groups.technitium = { };

    services = {

      ddclient.domains = [
        "${cfg.hostName}"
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
