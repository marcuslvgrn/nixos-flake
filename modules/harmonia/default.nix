{ config, lib, pkgs, ... }:

{
  system.activationScripts.harmonia-cache-keys = {
    text = ''
      KEY_DIR="/var/lib/harmonia"
      PRIVATE_KEY="$KEY_DIR/cache-priv-key.pem"
      PUBLIC_KEY="$KEY_DIR/cache-pub-key.pem"

      mkdir -p "$KEY_DIR"
      chmod 700 "$KEY_DIR"

      if [ ! -s "$PRIVATE_KEY" ] || [ ! -s "$PUBLIC_KEY" ]; then
        echo "Generating Harmonia signing keys..."

        TMP_DIR=$(mktemp -d "$KEY_DIR/.keygen.XXXXXX")
        trap 'rm -rf "$TMP_DIR"' EXIT

        ${pkgs.nix}/bin/nix-store \
          --generate-binary-cache-key \
          nixosTranfor-1 \
          "$TMP_DIR/cache-priv-key.pem" \
          "$TMP_DIR/cache-pub-key.pem"

        chmod 600 "$TMP_DIR/cache-priv-key.pem"
        chmod 644 "$TMP_DIR/cache-pub-key.pem"

        mv "$TMP_DIR/cache-priv-key.pem" "$PRIVATE_KEY"
        mv "$TMP_DIR/cache-pub-key.pem" "$PUBLIC_KEY"

        echo "Harmonia signing keys generated."
      fi
    '';
  };

  services.harmonia.cache = {
    enable = true;

    signKeyPaths = [
      "/var/lib/harmonia/cache-priv-key.pem"
    ];
  };

  networking.firewall.allowedTCPPorts = [ 5000 ];
}
