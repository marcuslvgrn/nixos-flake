{ lib, nixosConfig, pkgs, ... }:
{
  config = lib.mkIf (nixosConfig.services.tailscale.enable && nixosConfig.desktopEnvironment.enable) {
    xdg.configFile."autostart/tailscale-systray.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Tailscale Systray
      Exec=${pkgs.tailscale}/bin/tailscale systray
      Terminal=false
      NoDisplay=true
    '';
  };
}
