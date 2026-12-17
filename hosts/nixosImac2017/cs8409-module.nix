{
  fetchFromGitHub,
  kernel,
  lib,
  ...
}:
let
  kbuild = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build";
  kernelSource = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/source";

  # jackdanyell/imac18-3-cs8409-linux-audio at be90113:
  # The driver that actually works for iMac18,3 capture + speakers.
  # Based on davidjo/snd_hda_macbookpro, ported to the 6.17+ HDA API.
  jackdanyellSrc = fetchFromGitHub {
    owner = "jackdanyell";
    repo = "imac18-3-cs8409-linux-audio";
    rev = "be90113";
    hash = "sha256-mBxcMA51lLQVn5kZtmBhSS55Y+fFxUyLiFHDv0ybaM4=";
  };
in
kernel.stdenv.mkDerivation {
  pname = "imac-cs8409-linux-audio";
  version = "0.2-be90113";

  # No src to unpack — all source comes directly from Nix store paths.
  src = jackdanyellSrc;

  nativeBuildInputs = kernel.moduleBuildDependencies;
  dontStrip = true;
  dontPatch = true;
  dontUnpack = true;

  buildPhase = ''
    runHook preBuild

    # ── Set up a writable build tree ─────────────────────────────────────────
    mkdir -p build/hda
    cp -r ${kernelSource}/sound/hda/. build/hda/
    chmod -R u+w build/hda

    HDASRC="$PWD/build/hda"
    CIRRUS="$HDASRC/codecs/cirrus"
    DRIVER="${jackdanyellSrc}"

    # Replace Makefiles with jackdanyell's custom ones
    cp "$DRIVER/makefiles/Makefile"         "$HDASRC/Makefile"
    cp "$DRIVER/makefiles/Makefile_common"  "$HDASRC/common/Makefile"
    cp "$DRIVER/makefiles/Makefile_codecs"  "$HDASRC/codecs/Makefile"
    cp "$DRIVER/makefiles/Makefile_cirrus"  "$CIRRUS/Makefile"

    # Copy patch_cirrus/ header files into the cirrus directory
    for f in cirrus_apple.h patch_cirrus_boot84.h patch_cirrus_new84.h \
              patch_cirrus_real84.h patch_cirrus_hda_generic_copy.h \
              patch_cirrus_real84_i2c.h; do
      cp "$DRIVER/patch_cirrus/$f" "$CIRRUS/"
    done

    # Apply jackdanyell's patches to cs8409.c and cs8409.h.
    # The diffs patch *.orig -> * so rename first (mirrors the install script).
    mv "$CIRRUS/cs8409.c" "$CIRRUS/cs8409.c.orig"
    mv "$CIRRUS/cs8409.h" "$CIRRUS/cs8409.h.orig"
    pushd "$HDASRC" > /dev/null
    patch -p1 < "$DRIVER/patch_cs8409.c.diff"
    patch -p1 < "$DRIVER/patch_cs8409.h.diff"
    popd > /dev/null

    # Apply the omarchy headset-capture patch on top.
    # The patch uses i/ and w/ path prefixes, strip 2 levels.
    patch -p2 --directory="$CIRRUS" < "${./patches/cs8409-headset-capture.patch}" || true

    # Copy private HDA headers from the target kernel (must match ABI)
    cp "${kernelSource}/sound/hda/common/hda_local.h" "$CIRRUS/hda_local.h"
    cp "${kernelSource}/sound/hda/codecs/generic.h"   "$CIRRUS/hda_generic.h"

    # ── Build ─────────────────────────────────────────────────────────────────
    make -C "${kbuild}" \
      CFLAGS_MODULE="-DAPPLE_PINSENSE_FIXUP -DAPPLE_CODECS -DCONFIG_SND_HDA_RECONFIG=1 -Wno-unused-variable -Wno-unused-function" \
      M="$PWD/build/hda" \
      modules

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -D -m 0444 \
      build/hda/codecs/cirrus/snd-hda-codec-cs8409.ko \
      "$out/lib/modules/${kernel.modDirVersion}/updates/snd-hda-codec-cs8409.ko"
    runHook postInstall
  '';

  meta = {
    description = "Apple iMac18,3 CS8409/CS42L83 HD-audio codec module with capture support";
    homepage = "https://github.com/jackdanyell/imac18-3-cs8409-linux-audio";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
  };
}
