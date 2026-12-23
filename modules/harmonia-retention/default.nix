{ pkgs, ... }:

let
  cleanupHarmonia = pkgs.writeShellScript "cleanup-harmonia" ''
    set -euo pipefail

    ROOTS=/var/lib/harmonia-cache/roots

    # Remove GC roots older than 30 days.
    ${pkgs.findutils}/bin/find "$ROOTS" \
      -maxdepth 1 \
      -type l \
      -mtime +14 \
      -print \
      -delete

    # Reclaim store paths that no longer have GC roots.
    ${pkgs.nix}/bin/nix-collect-garbage
  '';
in
{
  systemd.tmpfiles.rules = [
    "d /var/lib/harmonia-cache/roots 0755 root root - -"
  ];

  systemd.services.harmonia-cache-cleanup = {
    description = "Remove expired Harmonia cache roots";

    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${cleanupHarmonia}";
    };
  };

  systemd.timers.harmonia-cache-cleanup = {
    description = "Daily Harmonia cache retention cleanup";

    wantedBy = [ "timers.target" ];

    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };
}

