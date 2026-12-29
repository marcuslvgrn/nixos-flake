
{ config, lib, pkgs, ... }:

let
  tailscaleLanRouting = pkgs.writeShellScript "tailscale-lan-routing" ''
    set -euo pipefail

    IP="${pkgs.iproute2}/bin/ip"
    AWK="${pkgs.gawk}/bin/awk"
    FLOCK="${pkgs.util-linux}/bin/flock"

    NETWORK="192.168.0.0/24"
    PRIORITY="5200"

    # Serialize simultaneous NetworkManager events.
    mkdir -p /run/lock
    exec 9>/run/lock/tailscale-lan-routing.lock
    "$FLOCK" -x 9

    # Check for a directly connected LAN route in the main table.
    if "$IP" -4 route show table main "$NETWORK" |
      "$AWK" -v network="$NETWORK" '
        $1 == network && /proto kernel/ && /scope link/ {
          found = 1
        }
        END { exit !found }
      '
    then
      # Check whether our policy rule already exists.
      if ! "$IP" -4 rule show |
        "$AWK" -v pref="''${PRIORITY}:" -v network="$NETWORK" '
          $1 == pref &&
          $2 == "from" &&
          $3 == "all" &&
          $4 == "to" &&
          $5 == network &&
          $6 == "lookup" &&
          $7 == "main" {
            found = 1
          }
          END { exit !found }
        '
      then
        # Remove any stale rule using our reserved priority.
        while "$IP" -4 rule del pref "$PRIORITY" 2>/dev/null; do
          :
        done

        "$IP" -4 rule add pref "$PRIORITY" \
          to "$NETWORK" lookup main
      fi
    else
      # No directly connected LAN route remains.
      while "$IP" -4 rule del pref "$PRIORITY" 2>/dev/null; do
        :
      done
    fi
  '';

  tailscaleLanDispatcher = pkgs.writeShellScript "tailscale-lan-dispatcher" ''
    ACTION="''${2:-}"

    case "$ACTION" in
      up|dhcp4-change|down|connectivity-change)
        exec ${tailscaleLanRouting}
        ;;
    esac

    exit 0
  '';

in
{
  config = lib.mkIf (config.networking.hostName != "nixosTranfor") {
    networking.networkmanager.dispatcherScripts = [
      {
        source = tailscaleLanDispatcher;
        type = "basic";
      }
    ];
  };
}

