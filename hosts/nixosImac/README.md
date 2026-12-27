# nixosImac host

This directory contains the NixOS configuration and hardware-specific support
for the 2017 Retina 5K iMac (iMac18,3).

## Layout

- `configuration.nix` contains host desktop and user-facing settings.
- `hw.nix` imports the hardware-specific modules below and defines the disk,
  swap, network-share and device rules for this machine.
- `facter.json` records the hardware report used by `hw.nix`.
- `imac5k-kernel/` builds the pinned Linux kernel with the native 5K display
  patches. The patch order and kernel version are defined in
  `imac5k-kernel/default.nix`.
- `audio/` builds the CS8409 audio module and configures the iMac audio profile,
  UCM files and jack handling. `audio/patches/` contains the headset capture
  fixes applied to the pinned audio-driver source by `cs8409-module.nix`.
- `macos-mode/` enables the Intel HD 630 while keeping it from claiming the
  internal display. It contains the headless VBT, udev rules and brightness
  shutdown helper. Its `patches/` directory contains the EFI `set_os` kernel
  patch required to expose the iGPU.
- `sleep/` contains the iMac-specific suspend support and its small XHCI
  helper module.

## Native 5K display patches

The display stack is based on the work in
[Mark Pronkin's iMac 5K Universal Linux Patcher](https://github.com/MarkPronkin/imac5k-universal-linux-patcher).
Its patch documentation is in the upstream
[`patches/README.md`](https://github.com/MarkPronkin/imac5k-universal-linux-patcher/blob/main/patches/README.md).
The upstream project develops and validates native 5K support for the tiled
Apple panel; this NixOS host builds that kernel-side support as part of its
kernel package instead of installing an `amdgpu` module over a distribution
kernel.

The patch files in `imac5k-kernel/patches/` are applied in this order:

1. `imac5k-lean-core-7.2.x.patch` enables the panel's second tile and the
   associated link and genlock behavior.
2. `imac5k-stitch-layer-7.x.patch` exposes the two tiles as one 5120×2880
   display and includes stitch-specific boot and resync fixes.
3. `5k-going-down-stop-resync.patch` and
   `5k-post-commit-link-recovery.patch` stop pending work during shutdown and
   recover tile-link loss after a display commit.
4. `5k-logical-modeset-guard.patch`,
   `5k-resume-drop-cached-peer.patch` and
   `5k-resume-arm-link-health.patch` guard modesets and restore link state and
   checks across resume.
5. `imacpro-slave-dp-panel-mode.patch`,
   `dce120-enable-crtc-reset.patch`,
   `dce12-multisync-master-first.patch` and
   `dce110-genlock-master-from-pipe0.patch` add the iMac Pro/Vega DCE fixes to
   the shared stack. Their hardware-specific paths are guarded in the driver.
6. `5k-resync-postpone-on-modeset.patch` handles resync scheduling during
   iMac Pro modesets, and `5k-root-plane-zero-width-guard.patch` prevents a
   zero-width root-tile plane from reaching DCE scaling code.

The host pins Linux 7.2.11, within the 7.1.x/7.2.x series documented by the
upstream patcher. Recheck upstream compatibility before changing the kernel
series; display-driver changes can require a re-port of the patches.

The EFI `set_os` patch is intentionally under `macos-mode/patches/`, because
its purpose is exposing the iMac18,3 iGPU for that mode, not implementing the
5K panel. It is still applied during the custom kernel build.

## Porting the `set_os` change from Arch to NixOS

Upstream's Arch implementation is the
[`imac-setos` mkinitcpio post hook](https://github.com/MarkPronkin/imac5k-universal-linux-patcher/blob/main/scripts/imac-setos).
After mkinitcpio builds a boot image, the hook edits the EFI stub model list
inside the UKI, or inside the `/boot/vmlinuz-*` image when GRUB loads the
kernel directly. It replaces the final, 15-byte `MacBookPro16,4` slot with
the NUL-padded `iMac18,3` name. The
[upstream macOS-mode guide](https://github.com/MarkPronkin/imac5k-universal-linux-patcher/blob/main/docs/macos-mode.md)
describes the hook and its role in the firmware setup.

This NixOS configuration makes the same one-slot change at kernel build time:

- `imac5k-kernel/default.nix` adds
  `macos-mode/patches/efi-stub-add-imac18-3-set-os.patch` to the kernel's
  `kernelPatches` list. The patch changes `x86-stub.c` before compilation and
  keeps the EFI stub's model-table size unchanged.
- Nix builds the kernel into immutable, content-addressed store paths. A
  post-build hook that edits the resulting kernel or UKI would mutate a build
  output after Nix created it. Applying the change to source instead makes it
  part of the reproducible kernel derivation, so there is no mkinitcpio
  post-hook to install or rerun after a kernel update.
- The Arch patcher normally rebuilds only `amdgpu` for the installed kernel,
  then edits the boot image for `set_os`. This flake builds a complete custom
  kernel from pinned Linux 7.2.11 source with the 5K and EFI patches together.
  Rebuilding the NixOS system produces a new kernel package containing both.
- The surrounding hardware setup is translated into NixOS options in
  `macos-mode/default.nix`: install the headless VBT as firmware and include
  it in the initrd, load `i915` early, set the kernel parameters, and generate
  the udev rules and brightness-save service from the Nix configuration.
  These replace the corresponding mutable files and boot hooks in the Arch
  setup.
- This module does not currently port the upstream-generated full-range ACPI
  brightness table (`make-bcl-table.py` / `acpi_override`). It configures the
  firmware backlight path and saves the selected level to NVRAM; those are
  separate from extending the firmware's advertised brightness range.

## Source and local integration

The 5K display implementation and its named follow-up fixes are tracked by the
upstream project linked above. This host's Nix expressions, kernel pin, patch
ordering and hardware integration are local to this flake. Check the upstream
patch notes and source revision when updating the local patch copies; the
directory organization alone does not automatically update them.
