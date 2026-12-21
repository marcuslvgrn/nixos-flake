{
  config,
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf config.services.harmonia.cache.enable {
    systemd.services.harmonia-keygen = {
      description = "Generate Harmonia binary cache signing keys";

      wantedBy = [ "multi-user.target" ];

      before = [
        "harmonia.service"
        "harmonia.socket"
      ];

      serviceConfig = {
        Type = "oneshot";
        User = "root";
        StateDirectory = "harmonia";
        StateDirectoryMode = "0700";
        UMask = "0077";
      };

      script = ''
        PRIVATE_KEY=/var/lib/harmonia/cache-priv-key.pem
        PUBLIC_KEY=/var/lib/harmonia/cache-pub-key.pem

        if [ ! -s "$PRIVATE_KEY" ] || [ ! -s "$PUBLIC_KEY" ]; then
          echo "Generating Harmonia signing keys..."

          ${pkgs.nix}/bin/nix-store \
            --generate-binary-cache-key \
            nixosTranfor-1 \
            "$PRIVATE_KEY" \
            "$PUBLIC_KEY"

          chmod 600 "$PRIVATE_KEY"
          chmod 644 "$PUBLIC_KEY"

          echo "Harmonia signing keys generated."
        else
          echo "Harmonia signing keys already exist."
        fi
      '';
    };

    services.harmonia.cache = {
      signKeyPaths = [
        "/var/lib/harmonia/cache-priv-key.pem"
      ];
    };

    networking.firewall.allowedTCPPorts = [ 5000 ];
  };
}
