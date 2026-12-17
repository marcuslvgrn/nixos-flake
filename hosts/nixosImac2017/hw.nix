{
  lib,
  pkgs,
  config,
  ...
}:
{
  imports = [
    ./imac5k-kernel.nix
    ./sleep.nix
    ./audio.nix
    ./macos-mode.nix
  ];

  # nixos-facter generates HW specific kernel options
  # to update, run 'sudo nix run nixpkgs#nixos-facter -- -o facter.json'
  hardware.facter.reportPath = ./facter.json;

  environment.systemPackages = (
    with pkgs;
    [
#      #    fprintd
          libva-utils
          vdpauinfo
          intel-gpu-tools
#      #    cifs-utils
    ]
  )
#  #      ++ (with pkgs-stable; [])
#  #      ++ (with pkgs-unstable; [])
#  # Uncomment either block above to pin specific packages to stable or unstable
#  # regardless of the host's defaultPkgChannel setting (see technitium for an example).
  ;

  swapDevices = [
    {
      device = "/swap/swapfile";
      size = 16 * 1024;
    }
  ];

  #  fileSystems."/mnt/nixosTranfor" = {
  #    device = "//nixosTranfor/data";
  #    fsType = "cifs";
  #    options = [
  #      "user,users"
  #      "uid=1000,gid=100"
  #      "file_mode=0664,dir_mode=0775"
  #    ];
  #  };


  fileSystems."/" = {
    device = "/dev/disk/by-partlabel/NIXOSROOT";
    fsType = "btrfs";
    options = [
      "subvol=@"
      "compress=zstd:1"
    ];
  };

  fileSystems."/swap" = {
    device = "/dev/disk/by-partlabel/NIXOSROOT";
    fsType = "btrfs";
    options = [
      "subvol=@swap"
      "compress=none"
    ];
  };

  fileSystems."/home" = {
    device = "/dev/disk/by-partlabel/NIXOSROOT";
    fsType = "btrfs";
    options = [
      "subvol=@home"
      "compress=zstd:1"
    ];
  };

  fileSystems."/efi" = {
    device = "/dev/disk/by-uuid/5F66-17ED";
    fsType = "vfat";
    options = [
      "fmask=0022"
      "dmask=0022"
    ];
  };


  ssd.enable = true;
  hardware.graphics = {
    enable = true;
    extraPackages = (
      with pkgs;
      [
        # intel-media-driver provides iHD VA-API support for the Intel HD 630
        # (Quick Sync H.264/HEVC encode+decode). Needed once the iGPU is visible
        # via macOS mode (i915 + headless VBT + snd_hda_core.gpu_bind=0).
        intel-media-driver
        #      intel-vaapi-driver  # older i965 driver, not needed for Kaby Lake
        #      libvdpau-va-gl
        #      vpl-gpu-rt
      ]
    )
    #        ++ (with pkgs-stable; [])
    #        ++ (with pkgs-unstable; [])
    # Uncomment either block above to pin specific packages to stable or unstable
    # regardless of the host's defaultPkgChannel setting (see technitium for an example).
    ;
  };
  #environment.sessionVariables = {
  #  LIBVA_DRIVER_NAME = "iHD";
  #  VDPAU_DRIVER = "va_gl";
  #};

}
