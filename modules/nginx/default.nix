{
  config,
  #  pkgs,
  lib,
  ...
}:
let
  cfg = config.nginxExternal;

  # Helper to build a vhost definition from a proxyHosts entry.
  mkVhost =
    host: proxyCfg:
    let
      loc = proxyCfg.locationPath or "/";
    in
    {
      enableACME = proxyCfg.enableACME;
      forceSSL = proxyCfg.forceSSL;
      serverName = host;
      extraConfig = lib.optionalString (proxyCfg.recommendedTlsSettings or false) ''
        # Recommended TLS settings
        ssl_protocols TLSv1.2 TLSv1.3;
        ssl_prefer_server_ciphers on;
        ssl_session_timeout 1d;
        ssl_session_cache shared:SSL:10m;
        ssl_session_tickets off;
      '';
      locations = {
        "${loc}" = {
          proxyPass = proxyCfg.target;
          extraConfig = ''
            ${lib.concatMapStringsSep "\n" (ip: "allow ${ip};") proxyCfg.allowedIPs}
            ${lib.optionalString (proxyCfg.allowedIPs != [ ]) "deny all;"}
            ${
              if (proxyCfg.recommendedProxySettings or false) then
                ''
                  # Recommended proxy settings
                  proxy_redirect          off;
                  proxy_set_header        Host $host;
                  proxy_set_header        X-Real-IP $remote_addr;
                  proxy_set_header        X-Forwarded-For $proxy_add_x_forwarded_for;
                  proxy_set_header        X-Forwarded-Proto $scheme;
                  proxy_set_header        X-Forwarded-Host $host;
                  proxy_set_header        X-Forwarded-Port $server_port;
                ''
              else
                ''
                  # Override globally inherited proxy headers and preserve the upstream host.
                  proxy_set_header        Host $proxy_host;
                ''
            }
                        ${proxyCfg.extraConfig or ""}
          '';
          # Prevent NixOS's global recommendedProxySettings from overriding
          # this host's setting; this module adds those headers conditionally above.
          recommendedProxySettings = false;
          proxyWebsockets = proxyCfg.proxyWebsockets;
        };
      };
    };

  # Submodule type for a single proxy host entry.
  proxyHostOpts = lib.types.submodule {
    options = {
      target = lib.mkOption {
        type = lib.types.str;
        description = "Backend URL to proxy to, e.g. http://192.168.0.1";
      };
      allowedIPs = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Allowed client IP addresses or CIDR ranges.";
      };
      recommendedProxySettings = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Add standard proxy headers (Host, X-Real-IP, etc.)";
      };
      recommendedTlsSettings = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Add recommended TLS settings to the vhost";
      };
      enableACME = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Request an ACME certificate for this proxy host.";
      };
      forceSSL = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Redirect HTTP requests to HTTPS for this proxy host.";
      };
      updateDdclient = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Register this proxy host with ddclient.";
      };
      locationPath = lib.mkOption {
        type = lib.types.str;
        default = "/";
        description = "Location path to proxy";
      };
      proxyWebsockets = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable WebSocket proxying for this host";
      };
      extraConfig = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Extra nginx location config";
      };
    };
  };
in
with lib;
{
  options = {
    nginxExternal = {
      enable = mkEnableOption "Enable nginx reverse proxy for external hosts";

      # Map of public hostname → proxy target and settings.
      # Define this in the host config, not here.
      proxyHosts = mkOption {
        type = types.attrsOf proxyHostOpts;
        default = { };
        description = "Attrset of public hostnames to proxy. Keys are hostnames, values are proxy settings.";
        example = {
          "myhost.example.com" = {
            target = "http://192.168.0.1";
            recommendedProxySettings = true;
            recommendedTlsSettings = true;
          };
        };
      };

      # Additional domains to register with ddclient that are not in proxyHosts
      # (e.g. services proxied elsewhere, like Plex, Portainer, Synology).
      extraDdclientDomains = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Extra domains to register with ddclient beyond those in proxyHosts.";
      };
    };
  };

  config = mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = [
      80
      443
    ];

    security.acme = {
      # Generate certificates only for proxy hosts that request ACME.
      certs = lib.genAttrs (builtins.filter (host: cfg.proxyHosts.${host}.enableACME) (
        builtins.attrNames cfg.proxyHosts
      )) (_: { });
    };

    services = {
      # Register all proxy hostnames + any extra ones with ddclient.
      ddclient.domains =
        (builtins.filter (host: cfg.proxyHosts.${host}.updateDdclient) (builtins.attrNames cfg.proxyHosts))
        ++ cfg.extraDdclientDomains;

      nginx = {
        enable = true;
        recommendedTlsSettings = true;
        recommendedOptimisation = true;
        recommendedGzipSettings = true;
        virtualHosts = lib.mapAttrs mkVhost cfg.proxyHosts;
      };
    };
  };
}
