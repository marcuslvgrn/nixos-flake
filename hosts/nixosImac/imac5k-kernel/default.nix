{ lib, pkgs, ... }:

let
  # The patcher documents and verifies its native-5K stack on Linux 7.1.x and
  # 7.2.x. Pin to 7.2.11, the newest 7.2 source release covered by its patch
  # notes; the nixos-26.11 default currently tracks 7.3.x, which is outside that
  # stated compatibility range.
  imac5kKernel = pkgs.callPackage "${pkgs.path}/pkgs/os-specific/linux/kernel/mainline.nix" {
    branch = "7.2";
    kernelPatches = [
      pkgs.kernelPatches.bridge_stp_helper
      pkgs.kernelPatches.request_key_helper
      {
        name = "imac5k-lean-core-7.2.x";
        patch = ./patches/imac5k-lean-core-7.2.x.patch;
      }
      {
        name = "imac5k-stitch-layer-7.x";
        patch = ./patches/imac5k-stitch-layer-7.x.patch;
      }
      {
        name = "5k-going-down-stop-resync";
        patch = ./patches/5k-going-down-stop-resync.patch;
      }
      {
        name = "5k-post-commit-link-recovery";
        patch = ./patches/5k-post-commit-link-recovery.patch;
      }
      {
        name = "5k-logical-modeset-guard";
        patch = ./patches/5k-logical-modeset-guard.patch;
      }
      {
        name = "5k-resume-drop-cached-peer";
        patch = ./patches/5k-resume-drop-cached-peer.patch;
      }
      {
        name = "5k-resume-arm-link-health";
        patch = ./patches/5k-resume-arm-link-health.patch;
      }
      # These four default-stack patches are guarded for iMac Pro / DCE 12 and
      # do not change the iMac18,3's Polaris / DCE 11.2 path.
      {
        name = "imacpro-slave-dp-panel-mode";
        patch = ./patches/imacpro-slave-dp-panel-mode.patch;
      }
      {
        name = "dce120-enable-crtc-reset";
        patch = ./patches/dce120-enable-crtc-reset.patch;
      }
      {
        name = "dce12-multisync-master-first";
        patch = ./patches/dce12-multisync-master-first.patch;
      }
      {
        name = "dce110-genlock-master-from-pipe0";
        patch = ./patches/dce110-genlock-master-from-pipe0.patch;
      }
      {
        name = "5k-resync-postpone-on-modeset";
        patch = ./patches/5k-resync-postpone-on-modeset.patch;
      }
      {
        name = "5k-root-plane-zero-width-guard";
        patch = ./patches/5k-root-plane-zero-width-guard.patch;
      }
      {
        name = "efi-stub-add-imac18-3-set-os";
        patch = ../macos-mode/patches/efi-stub-add-imac18-3-set-os.patch;
      }
    ];
    argsOverride = {
      src = pkgs.fetchurl {
        url = "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.2.11.tar.xz";
        hash = "sha256-/Q/EefmDqMBTE/E+nDYzD+ZlHPclOWdIxA1c2T+h5qQ=";
      };
      version = "7.2.11";
      modDirVersion = "7.2.11";
      extraMeta.branch = "7.2";
      ignoreConfigErrors = true;
    };
  };
in
{
  boot.kernelPackages = lib.mkForce (pkgs.linuxPackagesFor imac5kKernel);
  boot.kernelParams = [
    "amdgpu.tiled_stitch=1"
    "mem_sleep_default=s2idle"
  ];
}
