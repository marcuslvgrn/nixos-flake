{
  pkgs,
  ...
}:
{
  # nixos-facter generates HW specific kernel options
  # to update, run 'sudo nix run nixpkgs#nixos-facter -- -o facter.json'
  hardware.facter.reportPath = ./facter.json;

  fileSystems."/home" = {
    device = "/dev/disk/by-uuid/9d53dc2e-eb10-4124-8e68-a831ad02e217";
    fsType = "btrfs";
    options = [
      "subvol=@home"
      "compress=zstd:1"
    ];
  };

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/9d53dc2e-eb10-4124-8e68-a831ad02e217";
    fsType = "btrfs";
    options = [
      "subvol=@"
      "compress=zstd:1"
    ];
  };

  fileSystems."/efi" = {
    device = "/dev/disk/by-uuid/5216-CAAD";
    fsType = "vfat";
    options = [
      "fmask=0022"
      "dmask=0022"
    ];
  };

  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    open = false;
    branch = "legacy_580";
  };
  hardware.graphics = {
    enable = true;
    extraPackages = (
      with pkgs;
      [
        nvidia-vaapi-driver
        libvdpau-va-gl
      ]
    );
  };
  environment.systemPackages = (
    with pkgs;
    [
      libva-utils
      vdpauinfo
      nvtop
    ]
  );

  networking.interfaces.enp3s0.wakeOnLan.enable = true;

}
