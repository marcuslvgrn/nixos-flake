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

  services.xserver.videoDrivers = [ "nouveau" ];
  # Prevents nvidia to be forced
  hardware.facter.detected.graphics.enable = false;
  hardware.graphics = {
    enable = true;
    extraPackages = (
      with pkgs;
      [
        #      nvidia-vaapi-driver
        #libvdpau-va-gl
        #vpl-gpu-rt
        #])
        #++ (with pkgs-stable; [
        #
        #       ])
        #      ++ (with pkgs-unstable; [
        #
      ]
    );
  };
  environment.systemPackages = (
    with pkgs;
    [
      libva-utils
      vdpauinfo
      #(lib.hiPrio nvidiaSmi)
      # nvtop
      #])
      # Populate either block to pin specific packages to stable or unstable
      # regardless of the host's defaultPkgChannel setting (see technitium for an example).
      #++ (with pkgs-stable; [
      #
      #])
      #++ (with pkgs-unstable; [
      #
    ]
  );

  networking.interfaces.enp3s0.wakeOnLan.enable = true;

}
