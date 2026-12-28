{
  config,
  hostSettings,
  inputs,
  lib,
  ...
}:
let
  nixarchyInput =
    if hostSettings.defaultPkgChannel == "stable" then
      inputs.nixarchy-release
    else
      inputs.nixarchy-edge;
in
{
  # Import upstream unconditionally so its enable option is available to each
  # host configuration. The upstream option itself controls whether it is active.
  imports = [ nixarchyInput.nixosModules.nixarchy ];

  config = lib.mkIf config.programs.nixarchy.enable {
    # Apply Nixarchy's Home Manager module only on hosts that enable it.
    home-manager.sharedModules = [ nixarchyInput.homeManagerModules.nixarchy ];
    home-manager.users.lovgren = {
      programs.nixarchy.enable = true;
    };

    assertions = [
      {
        assertion = !config.omarchy.enable;
        message = "Enable either omarchy.enable or programs.nixarchy.enable, not both.";
      }
    ];

    programs.nixarchy.flake = lib.mkDefault config.omarchy.nixFlakePath;

    # Use the host's existing display manager (GDM in this flake) instead of
    # having Nixarchy enable a second SDDM instance.
    programs.nixarchy.displayManager = lib.mkForce false;
  };
}
