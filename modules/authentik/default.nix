{
  config,
  inputs,
  lib,
  ...
}:

let
  domain = "mlauthentik.dynv6.net";
in
{
  imports = [
    inputs.authentik-nix.nixosModules.default
  ];
  config = lib.mkIf config.services.authentik.enable {
    services.authentik = {

      environmentFile = config.sops.templates."authentik.env".path;
      worker = {
        listenHTTP = "127.0.0.1:9001";
        listenMetrics = "127.0.0.1:9301";
      };
      settings = {
        listen.http = [ "127.0.0.1:9000" ];
        disable_startup_analytics = true;
        avatars = "initials";
      };
    };

    sops.templates."authentik.env" = {
      content = ''
        AUTHENTIK_SECRET_KEY=${config.sops.placeholder.authentik-secret-key}
      '';
      mode = "0400";
    };

    sops.secrets.authentik-secret-key = {
      mode = "0400";
    };

    services.nginx.virtualHosts.${domain} = {
      forceSSL = true;
      enableACME = true;

      locations."/" = {
        extraConfig = ''
          allow 192.168.0.0/24;
          allow 100.64.0.0/10;
          deny all;
        '';

        proxyPass = "http://127.0.0.1:9000";
        proxyWebsockets = true;
        recommendedProxySettings = true;
      };
    };

    services.ddclient.domains = [ domain ];
  };
}
