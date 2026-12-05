{
  config,
  lib,
  ...
}:
let
  cfg = config.navidrome;
  serviceCfg = config.services.navidrome;
in
{
  options = {
    navidrome = {
      hostName = lib.mkOption {
        type = lib.types.str;
        default = "mlnavidrome.dynv6.net";
        description = "Hostname for navidrome nginx";
      };
    };
  };

  config.services = lib.mkIf serviceCfg.enable {
    ddclient.domains = [
      "${cfg.hostName}"
    ];
    navidrome = {
      settings = {
        MusicFolder = "/mnt/data/mp3";
      };
    };
    nginx = {
      virtualHosts.${cfg.hostName} = {
        forceSSL = true;
        enableACME = true;
        locations."/" = {
          proxyPass = "http://127.0.0.1:4533";
        };
      };
    };
  };
}
