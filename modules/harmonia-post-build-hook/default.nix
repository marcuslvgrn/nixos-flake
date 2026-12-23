{ pkgs, ... }:

let
  uploadToHarmonia = pkgs.writeShellScript "upload-to-harmonia" ''
    for path in $OUT_PATHS; do
      echo "Uploading $path to Harmonia"

      # Copy the output and its complete closure.
      ${pkgs.nix}/bin/nix copy \
        --recursive \
        --to ssh://root@nixosTranfor \
        "$path"

      # Give the uploaded output a dated GC root on the server.
      root="/var/lib/harmonia-cache/roots/$(date +%s%N)-$(basename "$path")"

      ${pkgs.openssh}/bin/ssh root@nixosTranfor \
        "nix-store --add-root '$root' --indirect --realise '$path'"
    done
  '';
in
{
  nix.settings.post-build-hook = "${uploadToHarmonia}";
}
