{
  description = "Marcus nix config";

  inputs = {
    #Nixpkgs
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    #Secrets management
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    #Home manager
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager-unstable = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # zicochaos/omarchy-nix: one NixOS integration for the Omarchy desktop.
    omarchy-nix-stable = {
      url = "github:zicochaos/omarchy-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
      inputs.hermes-agent.inputs.nixpkgs.follows = "nixpkgs";
      inputs.hyprland.inputs.nixpkgs.follows = "nixpkgs";
    };
    omarchy-nix-unstable = {
      url = "github:zicochaos/omarchy-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager-unstable";
      inputs.hermes-agent.inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.hyprland.inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # olafkfreund/nixarchy: a separate NixOS integration for Omarchy.
    nixarchy-release = {
      url = "github:olafkfreund/nixarchy/release";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-stable.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
      inputs.home-manager-stable.follows = "home-manager";
      inputs.nix-flatpak.follows = "nix-flatpak";
      inputs.sops-nix.follows = "sops-nix";
      inputs.hyprland.inputs.nixpkgs.follows = "nixpkgs";
      inputs.nix-skills.inputs.home-manager.follows = "home-manager";
      inputs.nixarchy-voice.inputs.home-manager.follows = "home-manager";
      inputs.zen-browser.inputs.home-manager.follows = "home-manager";
    };
    nixarchy-edge = {
      url = "github:olafkfreund/nixarchy/edge";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.nixpkgs-stable.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager-unstable";
      inputs.home-manager-stable.follows = "home-manager";
      inputs.nix-flatpak.follows = "nix-flatpak";
      inputs.sops-nix.follows = "sops-nix";
      inputs.hyprland.inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.nix-skills.inputs.home-manager.follows = "home-manager-unstable";
      inputs.nixarchy-voice.inputs.home-manager.follows = "home-manager-unstable";
      inputs.zen-browser.inputs.home-manager.follows = "home-manager-unstable";
    };
    #Disk partitioning
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    #Nix user repository
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak";
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixvim-unstable = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    artcraft = {
      url = "github:ipeglin/artcraft-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-anywhere = {
      url = "github:nix-community/nixos-anywhere";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    authentik-nix = {
      url = "github:nix-community/authentik-nix";
    };
  };

  outputs =
    inputs@{ self, ... }:
    let
      # Discover every directory under hosts; each one must be a complete host.
      hostEntries = builtins.readDir ./hosts;
      hostFolders = builtins.filter (hostname: hostEntries.${hostname} == "directory") (
        builtins.attrNames hostEntries
      );

      # Load hostSettings.nix, validate required values, and add shared host fields.
      mkHostCfg =
        hostname:
        let
          hostDir = ./hosts + "/${hostname}";
          hostSettingsFile = hostDir + "/hostSettings.nix";
          nixosModulePath = hostDir + "/configuration.nix";
          checkedNixosModulePath =
            if builtins.pathExists nixosModulePath then
              nixosModulePath
            else
              builtins.throw "hosts/${hostname}/configuration.nix is missing";
          hostSettings =
            if builtins.pathExists hostSettingsFile then
              import hostSettingsFile
            else
              builtins.throw "hosts/${hostname}/hostSettings.nix is missing — create it with stateVersion and defaultPkgChannel";
          stateVersion =
            if hostSettings ? stateVersion then
              hostSettings.stateVersion
            else
              builtins.throw "hosts/${hostname}/hostSettings.nix must define stateVersion";
          # Takes a channel name, fallback value, and required flag; returns a
          # validated "stable" or "unstable" string, or throws a host-specific error.
          resolveChannel =
            name: fallback: required:
            let
              isSet = builtins.hasAttr name hostSettings;
              channel = if isSet then hostSettings.${name} else fallback;
            in
            if required && !isSet then
              builtins.throw "hosts/${hostname}/hostSettings.nix must define ${name} as \"stable\" or \"unstable\""
            # builtins.elem verifies the channel is one of the supported values.
            else if
              builtins.elem channel [
                "stable"
                "unstable"
              ]
            then
              channel
            else
              builtins.throw "hosts/${hostname}/hostSettings.nix ${name} must be \"stable\" or \"unstable\"";
          defaultPkgChannel = resolveChannel "defaultPkgChannel" null true;
        in
        hostSettings
        // {
          inherit
            hostname
            stateVersion
            defaultPkgChannel
            ;
          system = "x86_64-linux";
          nixosModulePath = checkedNixosModulePath;
        };

      allHostCfgs = map mkHostCfg hostFolders;

      # Import a nixpkgs input with the host's shared system and package settings.
      mkPkgs =
        nixpkgs: hostSettings: overlays:
        import nixpkgs {
          localSystem = hostSettings.system;
          config.allowUnfree = true;
          inherit overlays;
        };

      # Assemble one complete NixOS configuration from a validated host config.
      mkSystem =
        hostSettings:
        let
          overlays = [
            inputs.nur.overlays.default
            self.overlays.firefox
          ];
          # ------------------------------------------------------------
          # Define nixpkgs variants for stable and unstable
          # ------------------------------------------------------------
          pkgs-stable = mkPkgs inputs.nixpkgs hostSettings overlays;
          pkgs-unstable = mkPkgs inputs.nixpkgs-unstable hostSettings overlays;
          # This is the chosen nixpkg based on configuration
          useStable = hostSettings.defaultPkgChannel == "stable";
          #For choosing the correct input libs based on configuration
          inputLib = if useStable then inputs.nixpkgs.lib else inputs.nixpkgs-unstable.lib;
          homeManagerInput = if useStable then inputs.home-manager else inputs.home-manager-unstable;
          homeManagerModule = homeManagerInput.nixosModules.home-manager;
        in
        {
          name = hostSettings.hostname;
          value = inputLib.nixosSystem {
            system = hostSettings.system;
            modules = [
              {
                nixpkgs = {
                  config.allowUnfree = true;
                  inherit overlays;
                };
              }
              #load default.nix in the modules directory, will import all modules
              ./modules
              #load the correct home-manager module depending on configuration
              homeManagerModule
              #common configuration
              ./common/configuration.nix
              #host specific configuration
              hostSettings.nixosModulePath
              {
                #For printing commit messages in nixos-generations
                system.configurationRevision = if self ? dirtyRev then self.dirtyRev else self.rev or null;
              }
            ];
            specialArgs = {
              inherit hostSettings;
              inherit
                inputs
                pkgs-stable
                pkgs-unstable
                inputLib
                ;
            };
          };
        };
    in
    {
      overlays.firefox = import ./overlays/firefox.nix;
      formatter.x86_64-linux = inputs.nixpkgs.legacyPackages.x86_64-linux.nixfmt;
      # Assemble all host configurations as NixOS systems.
      nixosConfigurations = builtins.listToAttrs (map mkSystem allHostCfgs);
      # Expose pinned nixos-anywhere so install.sh can use it via `nix run .#nixos-anywhere`
      apps.x86_64-linux.nixos-anywhere = {
        type = "app";
        program = "${inputs.nixos-anywhere.packages.x86_64-linux.nixos-anywhere}/bin/nixos-anywhere";
        meta.description = "Pinned nixos-anywhere deployment tool";
      };
    };
}
