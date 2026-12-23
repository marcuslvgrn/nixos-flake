{ pkgs, ... }:

let
  uploadToHarmonia = pkgs.writeShellScript "upload-to-harmonia" ''
    set -euo pipefail

    for path in $OUT_PATHS; do
      echo "Uploading $path to Harmonia"

      ${pkgs.coreutils}/bin/env -u OUT_PATHS -u DRV_PATH \
        ${pkgs.nix}/bin/nix copy \
          --to ssh://root@nixosTranfor \
          "$path"

      root="/var/lib/harmonia-cache/roots/$(date +%s%N)-$(basename "$path")"

      ${pkgs.coreutils}/bin/env -u OUT_PATHS -u DRV_PATH \
        ${pkgs.openssh}/bin/ssh root@nixosTranfor \
          "env -u OUT_PATHS -u DRV_PATH nix-store --add-root '$root' --indirect --realise '$path'"
    done
  '';
in
{
  nix.settings.post-build-hook = "${uploadToHarmonia}";
}
