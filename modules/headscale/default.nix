{ lib, config, ... }:

let
  #  headplane-domain = "mlheadscale.dynv6.net";
  #  headscale-domain = "mlheadscale.dynv6.net";
  domain = "mlheadscale.dynv6.net";
in
{
  options = {
    services.headplane.UI-managed = lib.mkEnableOption "Enables UI managed settings";
  };
  config = {
    services = lib.mkIf config.services.headscale.enable {
      ddclient.domains = [
        #"${headscale-domain}"
        #"${headscale-domain}"
        "${domain}"
      ];
      headscale = {
        settings = {
          # UI managed override
          headscale.config_path = lib.mkIf config.services.headplane.UI-managed "/var/lib/headscale/headscale.yaml";
          address = "0.0.0.0";
          port = 8080;
          #server_url = "https://${headscale-domain}";
          server_url = "https://${domain}";
          #noise.private_key_path = "/var/lib/headscale/noise_private.key";
          dns = {
            override_local_dns = false;
            nameservers.global = [ "192.168.0.6" ];
            search_domains = [ "local" ];
            #nameservers.split = {
            #  "foo.bar.com" = [ "1.1.1.1" ];
            #};
            base_domain = "local";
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
            config_path = lib.mkIf config.services.headplane.UI-managed config.services.headscale.settings.headscale.config_path;
          };
          server = {
            port = 3001;
            cookie_secret_path = config.sops.secrets.headplane-cookie.path;
          };
        };
      };

      #nginx.virtualHosts.${headscale-domain} = {
      nginx.virtualHosts.${domain} = {
        forceSSL = true;
        enableACME = true;
        locations."/" = {
          proxyPass = "http://localhost:${toString config.services.headscale.port}";
          proxyWebsockets = true;
        };
        locations."/admin" = {
          proxyPass = "http://localhost:${toString config.services.headplane.settings.server.port}";
          proxyWebsockets = true;
        };
      };
      #nginx.virtualHosts.${headplane-domain} = {
      #nginx.virtualHosts.${domain} = {
      #  forceSSL = true;
      #  enableACME = true;
      #  locations."/admin" = {
      #    proxyPass = "http://localhost:${toString config.services.headplane.settings.server.port}";
      #    proxyWebsockets = true;
      #  };
      #};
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
