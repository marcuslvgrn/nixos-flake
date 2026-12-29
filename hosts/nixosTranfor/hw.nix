{
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ./disk-config.nix
  ];

  # nixos-facter generates HW specific kernel options
  # to update, run 'sudo nix run nixpkgs#nixos-facter -- -o facter.json'
  hardware.facter.reportPath = ./facter.json;

  # There is an SSD
  ssd.enable = true;

  # enable routing between network cards
  boot.kernel.sysctl."net.ipv4.ip_forward" = 1;

  networking = {
    nat = {
      enable = true;
      externalInterface = "eno1";
      internalInterfaces = [ "enp1s0" ];
      forwardPorts = [
        {
          sourcePort = 80;
          destination = "192.168.0.6:80";
          proto = "tcp";
        }
        {
          sourcePort = 443;
          destination = "192.168.0.6:443";
          proto = "tcp";
        }
      ];
    };
    useDHCP = lib.mkForce false;
    interfaces.enp1s0 = {
      wakeOnLan.enable = true;
      ipv4.addresses = [
        {
          address = "192.168.0.6";
          prefixLength = 24;
        }
      ];
    };
    # in case tailscale is down, use local dns and search
    nameservers = [ "192.168.0.6" ];
    search = [ "home" ];
  };
  # Because a printed warning about this
  systemd.services.tailscale-udp-gro = {
    description = "Enable UDP GRO forwarding for Tailscale";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ethtool}/bin/ethtool -K eno1 rx-udp-gro-forwarding on rx-gro-list off";
    };
  };
}
