{ pkgs, ... }:

let
  uploadToHarmonia = pkgs.writeShellScript "upload-to-harmonia" ''
    printf '%s\n' "$OUT_PATHS" |
    ${pkgs.findutils}/bin/xargs -r \
    ${pkgs.nix}/bin/nix copy \
    --no-recursive \
    --to ssh://root@nixosTranfor
  '';
in
{
  nix.settings.post-build-hook = "${uploadToHarmonia}";
}
