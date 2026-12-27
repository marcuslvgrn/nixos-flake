{ fetchFromGitHub, lib, rustPlatform, ... }:

let
  src = fetchFromGitHub {
    owner = "chadmed";
    repo = "bankstown";
    rev = "e9829c9bccf5ed73768135c0ddd506f5a6690f9e";
    hash = "sha256-IThXEY+mvT2MCw0PSWU/182xbUafd6dtm6hNjieLlKg=";
  };
in
rustPlatform.buildRustPackage {
  pname = "bankstown-lv2";
  version = "1.1.0";
  inherit src;
  cargoLock.lockFile = "${src}/Cargo.lock";
  doCheck = false;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib/lv2/bankstown.lv2"
    install -m 0755 target/x86_64-unknown-linux-gnu/release/libbankstown.so \
      "$out/lib/lv2/bankstown.lv2/bankstown.so"
    install -m 0644 bankstown.ttl manifest.ttl "$out/lib/lv2/bankstown.lv2/"
    runHook postInstall
  '';

  meta = {
    description = "Bankstown LV2 bass enhancement plugin for iMac speaker tuning";
    homepage = "https://github.com/chadmed/bankstown";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
