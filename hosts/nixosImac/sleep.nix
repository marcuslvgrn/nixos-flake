{ config, pkgs, ... }:

let
  thunderboltSleepHook = pkgs.writeShellScript "imac-tb-sleep-hook" ''
    set -uo pipefail
    PATH=${pkgs.coreutils}/bin
    DRV_DIR=/sys/bus/pci/drivers/thunderbolt
    STATE=/run/imac-tb-sleep-hook
    log() { echo "imac-tb-sleep-hook: $*"; }
    case "''${1:-}" in
      pre)
        : > "$STATE"
        for dev in "$DRV_DIR"/0000:*; do
          [[ -e $dev ]] || continue
          bdf=''${dev##*/}
          if ( echo "$bdf" > "$DRV_DIR/unbind" ) 2>/dev/null; then
            echo "$bdf" >> "$STATE"
            log "unbound $bdf for sleep"
          else
            log "could not unbind $bdf"
          fi
        done
        ;;
      post)
        [[ -s $STATE ]] || exit 0
        while read -r bdf; do
          if ( echo "$bdf" > "$DRV_DIR/bind" ) 2>/dev/null; then
            log "rebound $bdf after resume"
          else
            log "could not rebind $bdf"
          fi
        done < "$STATE"
        rm -f "$STATE"
        ;;
    esac
    exit 0
  '';

  wifiSleepHook = pkgs.writeShellScript "imac-wifi-sleep-hook" ''
    set -uo pipefail
    PATH=${pkgs.coreutils}/bin
    DRV_DIR=/sys/bus/pci/drivers/brcmfmac
    DEV_DIR=/sys/bus/pci/devices
    STATE=/run/imac-wifi-sleep-hook
    BCM43602=0x14e4:0x43ba
    log() { echo "imac-wifi-sleep-hook: $*"; }
    case "''${1:-}" in
      pre)
        : > "$STATE"
        for dev in "$DRV_DIR"/0000:*; do
          [[ -e $dev ]] || continue
          bdf=''${dev##*/}
          id="$(cat "$DEV_DIR/$bdf/vendor" 2>/dev/null):$(cat "$DEV_DIR/$bdf/device" 2>/dev/null)"
          [[ $id == "$BCM43602" ]] || continue
          if ( echo "$bdf" > "$DRV_DIR/unbind" ) 2>/dev/null; then
            echo "$bdf" >> "$STATE"
            log "unbound $bdf for sleep"
          else
            log "could not unbind $bdf; suspend may fail"
          fi
        done
        ;;
      post)
        [[ -s $STATE ]] || exit 0
        while read -r bdf; do
          if ( echo "$bdf" > "$DRV_DIR/bind" ) 2>/dev/null; then
            log "rebound $bdf after resume"
          else
            log "could not rebind $bdf"
          fi
        done < "$STATE"
        rm -f "$STATE"
        ;;
    esac
    exit 0
  '';
in
{
  boot.extraModulePackages = [
    (pkgs.callPackage ./imac5k-xhci-d0.nix {
      kernel = config.boot.kernelPackages.kernel;
    })
  ];
  boot.kernelModules = [ "imac5k_xhci_d0" ];

  environment.etc."systemd/system-sleep/imac-tb-sleep-hook" = {
    source = thunderboltSleepHook;
    mode = "0755";
  };
  environment.etc."systemd/system-sleep/imac-wifi-sleep-hook" = {
    source = wifiSleepHook;
    mode = "0755";
  };

  systemd.sleep.settings.Sleep = {
    MemorySleepMode = "s2idle";
    AllowHibernation = "no";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };
}
