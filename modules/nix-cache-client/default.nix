{ ... }:

{
  nix.settings = {
    extra-substituters = [
      "http://nixosTranfor:5000"
    ];

    extra-trusted-public-keys = [
      "nixosTranfor-1:J+i1crJu0OEVnArIIWAVQUjoCV/6gf9tGAkzL4MXFsA="
    ];
  };
}
