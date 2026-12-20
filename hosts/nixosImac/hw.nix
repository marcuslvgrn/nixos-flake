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
  intel-gpuacc.enable = true;

  # Disable wake from all USB devices, including the Bluetooth adapter.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", TEST=="power/wakeup", ATTR{power/wakeup}="disabled"
  '';
}
