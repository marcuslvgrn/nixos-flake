{ pkgs, ... }:

let
  headlessVbt = pkgs.runCommand "imac18-3-headless-vbt" { } ''
    mkdir -p "$out/lib/firmware/imac18-3"
    cp ${./headless-vbt.bin} "$out/lib/firmware/imac18-3/headless-vbt.bin"
  '';

  nvramSave = pkgs.writeShellScript "imac-backlight-nvram" (builtins.readFile ./imac-backlight-nvram);

  udevRules = builtins.readFile ./62-imac-smbus-acpi.rules
    + "\n"
    + builtins.readFile ./61-imac-dri-names.rules;
in
{
  # The iMac18,3 exposes the Intel HD 630 only after the EFI stub calls Apple's
  # set_os protocol. The kernel patch adds that call; this headless VBT keeps
  # i915 from claiming the panel while retaining Quick Sync access.
  hardware.firmware = [ headlessVbt ];
  boot.initrd.kernelModules = [ "i915" ];
  # i915 loads in the initrd, before the root filesystem and the normal
  # firmware search path are available. Include this custom VBT there too.
  boot.initrd.extraFirmwarePaths = [ "imac18-3/headless-vbt.bin" ];
  boot.kernelParams = [
    "snd_hda_core.gpu_bind=0"
    "i915.disable_display=1"
    "i915.vbt_firmware=imac18-3/headless-vbt.bin"
    "module_blacklist=i2c_i801"
  ];

  services.udev.extraRules = udevRules;

  systemd.services.imac-backlight-nvram = {
    description = "Save iMac18,3 panel brightness to Apple NVRAM at shutdown";
    after = [ "systemd-backlight@backlight:acpi_video0.service" ];
    unitConfig.ConditionPathExists = "/sys/class/backlight/acpi_video0";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = nvramSave;
      Environment = "PATH=${pkgs.coreutils}/bin:${pkgs.gnused}/bin:${pkgs.e2fsprogs}/bin";
    };
  };
}
