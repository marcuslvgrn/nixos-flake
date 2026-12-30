{ lib, config, ... }:

let
  headplane-domain = "mlheadplane.dynv6.net";
  headscale-domain = "mlheadscale.dynv6.net";
  UI-managed = config.services.headscale.UI-managed;
in
{
  options = {
    services.headscale.UI-managed = lib.mkEnableOption "Enables UI managed settings";
  };
  config = lib.mkIf config.services.headscale.enable {
    environment.etc."headscale/acl.hujson".source = ./acl.hujson;
    services = {
      ddclient.domains = [
        "${headplane-domain}"
        "${headscale-domain}"
      ];
      headscale = {
        settings = {
          # UI managed override
          headscale.config_path = lib.mkIf UI-managed "/var/lib/headscale/headscale.yaml";
          address = "0.0.0.0";
          port = 8080;
          server_url = "https://${headscale-domain}";
          #noise.private_key_path = "/var/lib/headscale/noise_private.key";
          policy = {
            mode = "file";
            path = "/etc/headscale/acl.hujson";
          };
          dns = {
            magic_dns = true;
            base_domain = "tailnet";
            override_local_dns = true;
            nameservers.global = [ "100.64.0.7" ];
            search_domains = [ "home" ];
            #nameservers.split = {
            #  "home" = [ "192.168.0.6" ];
            #};
          };
          logtail.enabled = false;
        };
      };

      headplane = {
        enable = true;
        settings = {
          headscale = {
            api_key_path = config.sops.secrets.headplane-api-key.path;
            # To use the UI managed override from above
            config_path = lib.mkIf UI-managed config.services.headscale.settings.headscale.config_path;
          };
          server = {
            port = 3001;
            base_url = "https://${headplane-domain}";
            cookie_secret_path = config.sops.secrets.headplane-cookie.path;
            cookie_secure = true;
          };
        };
      };

      nginx.virtualHosts.${headscale-domain} = {
        forceSSL = true;
        enableACME = true;
        locations."/" = {
          proxyPass = "http://localhost:${toString config.services.headscale.port}";
          proxyWebsockets = true;
        };
      };
      nginx.virtualHosts.${headplane-domain} = {
        forceSSL = true;
        enableACME = true;
        locations."/" = {
          extraConfig = ''
            allow 100.64.0.0/10;
            deny all;
          '';
          proxyPass = "http://localhost:${toString config.services.headplane.settings.server.port}";
          proxyWebsockets = true;
          recommendedProxySettings = true;
        };
      };
    };

    sops.secrets = {
      "headplane-api-key" = {
        owner = config.services.headscale.user;
        group = config.services.headscale.group;
        mode = "0440";
      };
      "headplane-cookie" = {
        owner = config.services.headscale.user;
        group = config.services.headscale.group;
        mode = "0440";
      };
    };

    environment.systemPackages = [ config.services.headscale.package ];
  };
}
