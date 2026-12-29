{
  config,
  lib,
  pkgs,
  ...
}:

{
  networking.networkmanager.dispatcherScripts = [
    {
      source = pkgs.writeShellScript "tailscale-lan-routing" ''
        INTERFACE="$1"
        ACTION="$2"
        RULE="5200"
        NETWORK="192.168.0.0/24"

        case "$ACTION" in
          up|dhcp4-change)
            if ip -4 route show dev "$INTERFACE" | grep -q "$NETWORK"; then
              ip rule del pref "$RULE" 2>/dev/null || true
              ip rule add pref "$RULE" to "$NETWORK" lookup main
            fi
            ;;
          down)
            ip rule del pref "$RULE" 2>/dev/null || true
            ;;
        esac
      '';
      type = "basic";
    }
  ];
}
