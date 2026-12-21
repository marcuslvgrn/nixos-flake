{
  config,
  lib,
  ...
}:

{
  config = lib.mkIf config.services.harmonia.cache.enable {
    sops.secrets.harmonia-cache-private-key = {};

    services.harmonia.cache = {
      signKeyPaths = [
        config.sops.secrets.harmonia-cache-private-key.path
      ];
    };

    networking.firewall.allowedTCPPorts = [ 5000 ];
  };
}
