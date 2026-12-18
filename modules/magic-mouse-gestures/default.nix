{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.magicMouseGestures;

  src = pkgs.fetchFromGitHub {
    owner = "Salacfrantisek";
    repo = "magic-mouse-wayland-gestures";
    rev = "23a4b366abb41510f32bd1e29268b68054e2751d";
    hash = "sha256-gHyFQ2/y07oE7CXxeJeTt9RvczHD+Wghuxgxgeb7n0k=";
  };

  python = pkgs.python3.withPackages (ps: [ ps.evdev ]);

  udevRules = pkgs.writeTextFile {
    name = "magic-mouse-wayland-gestures-udev-rules";
    destination = "/etc/udev/rules.d/70-magic-mouse-wayland-gestures.rules";
    text = ''
      # Give the active local desktop user access to this Magic Mouse 2 only.
      # This rule sorts before systemd's 73-seat-late.rules uaccess handling.
      SUBSYSTEM=="hidraw", KERNELS=="0005:004C:0269.*", MODE="0660", TAG+="uaccess"

      # The gesture service creates restricted virtual devices via uinput.
      KERNEL=="uinput", SUBSYSTEM=="misc", MODE="0660", TAG+="uaccess", OPTIONS+="static_node=uinput"
    '';
  };
in
{
  options.magicMouseGestures = {
    enable = lib.mkEnableOption "Magic Mouse Wayland gestures";

    user = lib.mkOption {
      type = lib.types.str;
      default = "lovgren";
      description = "Desktop user whose Home Manager session runs the Magic Mouse gesture services.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Keep kernel pointer motion and buttons intact. The userspace service takes
    # over scrolling and emits the additional scroll/gesture devices.
    boot.kernelModules = [ "uinput" ];
    boot.extraModprobeConfig = ''
      options hid_magicmouse scroll_acceleration=0 scroll_speed=22 emulate_scroll_wheel=0 emulate_3button=1
    '';

    services.udev.packages = [ udevRules ];

    environment.systemPackages = [ pkgs.ydotool ];

    home-manager.users.${cfg.user}.systemd.user.services = {
      magic-mouse-wayland-gestures = {
        Unit = {
          Description = "Magic Mouse 2 Wayland Gestures";
          Documentation = "https://github.com/Salacfrantisek/magic-mouse-wayland-gestures";
          PartOf = [ "graphical-session.target" ];
          After = [
            "graphical-session-pre.target"
            "magic-mouse-wayland-gestures-ydotool.service"
          ];
          Wants = [ "magic-mouse-wayland-gestures-ydotool.service" ];
        };
        Service = {
          Type = "simple";
          ExecStart = "${python}/bin/python ${src}/magic_mouse_gestures.py";
          Environment = [ "YDOTOOL_SOCKET=%t/magic-mouse-wayland-gestures.sock" ];
          Restart = "on-failure";
          RestartSec = 5;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ProtectKernelTunables = true;
          ProtectControlGroups = true;
          RestrictSUIDSGID = true;
          LockPersonality = true;
          MemoryDenyWriteExecute = true;
          RestrictRealtime = true;
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };

      magic-mouse-wayland-gestures-ydotool = {
        Unit = {
          Description = "Keyboard-only ydotoold for Magic Mouse gestures";
          PartOf = [ "magic-mouse-wayland-gestures.service" ];
        };
        Service = {
          Type = "simple";
          ExecStart = "${pkgs.ydotool}/bin/ydotoold --mouse-off --socket-path=%t/magic-mouse-wayland-gestures.sock";
          Restart = "on-failure";
          RestartSec = 2;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ProtectKernelTunables = true;
          ProtectControlGroups = true;
          RestrictSUIDSGID = true;
          LockPersonality = true;
          MemoryDenyWriteExecute = true;
          RestrictRealtime = true;
        };
      };
    };
  };
}
