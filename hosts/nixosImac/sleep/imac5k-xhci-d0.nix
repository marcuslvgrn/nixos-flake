{ kernel, lib, ... }:

let
  kbuild = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build";
in
kernel.stdenv.mkDerivation {
  pname = "imac5k-xhci-d0";
  version = "0.1.0";
  dontUnpack = true;
  nativeBuildInputs = kernel.moduleBuildDependencies;
  dontStrip = true;

  buildPhase = ''
    runHook preBuild
    cp ${./imac5k_xhci_d0.c} imac5k_xhci_d0.c
    echo "obj-m += imac5k_xhci_d0.o" > Kbuild
    make -C ${kbuild} ${lib.escapeShellArgs kernel.commonMakeFlags} M="$PWD" modules
    make -C ${kbuild} ${lib.escapeShellArgs kernel.commonMakeFlags} \
      M="$PWD" INSTALL_MOD_PATH="$PWD/module-install" \
      CONFIG_MODULE_COMPRESS_ALL= DEPMOD=true modules_install
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -D -m 0444 module-install/lib/modules/${kernel.modDirVersion}/updates/imac5k_xhci_d0.ko \
      "$out/lib/modules/${kernel.modDirVersion}/updates/imac5k_xhci_d0.ko"
    # This kernel signs modules with kmodigest and consumes each module's
    # adjacent certificate when assembling modules.cer.
    install -D -m 0444 module-install/lib/modules/${kernel.modDirVersion}/updates/imac5k_xhci_d0.ko.cer \
      "$out/lib/modules/${kernel.modDirVersion}/updates/imac5k_xhci_d0.ko.cer"
    runHook postInstall
  '';

  meta = {
    description = "Avoid Apple's XHC1 ACPI power methods resetting iMac18,3 on second sleep";
    homepage = "https://github.com/MarkPronkin/imac5k-universal-linux-patcher";
    license = lib.licenses.gpl2;
    platforms = lib.platforms.linux;
  };
}
