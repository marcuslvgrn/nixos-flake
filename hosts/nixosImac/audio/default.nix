{ config, pkgs, ... }:

let
  bankstown = pkgs.callPackage ./bankstown-lv2.nix { };
  lspPlugins = pkgs.lsp-plugins;

  eqConfig = builtins.replaceStrings
    [
      "/usr/share/imac-audio/"
      "iMac 17,1"
      "audio_effect.iMac-convolver"
      "effect_output.iMac 17,1-convolver"
      "\"node.virtual\": \"true\""
      "\"node.dont-fallback\": \"false\""
      "\"target.object\": \"alsa_output.pci-0000_00_1f.3.analog-surround-40\","
    ]
    [
      "${./imac-audio}/"
      "iMac"
      "audio_effect.iMac-convolver"
      "omarchy_speaker_tuning_imac5k_output"
      "\"node.virtual\": \"false\""
      "\"node.dont-fallback\": \"true\""
      "\"target.object\": \"alsa_output.pci-0000_00_1f.3.analog-surround-40\",\n                \"node.dont-move\": \"true\","
    ]
    (builtins.readFile ./imac-audio/iMacAudio.conf);

  jackSwitch = pkgs.writeShellScript "imac-audio-jack-switch" (builtins.readFile ./imac-audio-jack-switch);

  ucmCard = builtins.path {
    name = "imac18-3-ucm-card.conf";
    path = ./ucm2 + "/HDA Intel PCH at 0x92720000 irq 50.conf";
  };

  # Prefer the Go+Play BT speaker when its audio sink is available.
  preferredAudio = pkgs.writeShellScript "imac-preferred-audio" ''
    set -uo pipefail

    pa() { ${pkgs.pulseaudio}/bin/pactl "$@"; }
    jq() { ${pkgs.jq}/bin/jq "$@"; }
    sleep() { ${pkgs.coreutils}/bin/sleep "$@"; }

    reconcile() {
      local sinks bluetooth speakers headphones target current inputs id
      sinks=$(pa --format=json list sinks 2>/dev/null) || return
      bluetooth=$(printf '%s' "$sinks" | jq -r '
        [.[] | select(.name | startswith("bluez_output.")) |
         select([.description, .properties["device.description"],
                 .properties["node.description"], .properties["device.nick"],
                 .properties["device.alias"], .properties["bluez.alias"]] |
                any(.[]; (. // "" | ascii_downcase | contains("go+play bt")))) |
         .name] | .[0] // empty')
      speakers=$(printf '%s' "$sinks" | jq -r '
        .[] | select(.name == "audio_effect.iMac-convolver") | .name')
      headphones=$(printf '%s' "$sinks" | jq -r '
        .[] | select(.name == "alsa_output.pci-0000_00_1f.3.analog-stereo") | .name')

      # The jack service temporarily replaces the tuned speakers with the
      # stereo headphone output when headphones are plugged in.
      target=$bluetooth
      [[ -n $target ]] || target=$speakers
      [[ -n $target ]] || target=$headphones
      [[ -n $target ]] || return

      current=$(pa get-default-sink 2>/dev/null) || return
      [[ $current != "$target" ]] || return
      inputs=$(pa --format=json list sink-inputs 2>/dev/null | jq -r --arg old "$current" --argjson sinks "$sinks" '
        ($sinks[] | select(.name == $old) | .index) as $old_id |
        .[] | select(.sink == $old_id) | .index') || inputs=

      if pa set-default-sink "$target"; then
        echo "Default output -> $target"
        for id in $inputs; do
          pa move-sink-input "$id" "$target" || echo "Could not move stream $id" >&2
        done
      fi
    }

    while true; do
      reconcile
      while IFS= read -r event; do
        case "$event" in
          *" on sink #"*)
            sleep 0.5
            reconcile
            ;;
        esac
      done < <(pa subscribe 2>/dev/null)
      sleep 2
    done
  '';

  waitForSpeaker = pkgs.writeShellScript "imac-speaker-eq-wait" ''
    target=alsa_output.pci-0000_00_1f.3.analog-surround-40
    for _ in $(${pkgs.coreutils}/bin/seq 1 60); do
      if ${pkgs.pipewire}/bin/pw-cli ls Node 2>/dev/null | ${pkgs.gnugrep}/bin/grep -qF "$target"; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 0.5
    done
    echo "iMac speaker EQ: the 4-channel speaker device did not appear" >&2
    exit 1
  '';
in
{
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  boot.extraModulePackages = [
    (pkgs.callPackage ./cs8409-module.nix {
      kernel = config.boot.kernelPackages.kernel;
    })
  ];
  boot.kernelModules = [ "snd_hda_codec_cs8409" ];

  environment.etc = {
    "alsa/ucm2/conf.d/HDA-Intel/HDA Intel PCH at 0x92720000 irq 50.conf".source = ucmCard;
    "alsa/ucm2/conf.d/HDA-Intel/HDA Intel PCH at 0x92720000 irq 50/HiFi.conf".source =
      ./ucm2/HiFi.conf;
  };

  home-manager.users.lovgren = {
    home.packages = [ bankstown lspPlugins ];

    xdg.configFile = {
      "pipewire/imac-speaker-eq.conf".text = ''
        context.properties = { log.level = 0 }
        context.spa-libs = {
          audio.convert.* = audioconvert/libspa-audioconvert
          support.* = support/libspa-support
        }
        context.modules = [
          { name = libpipewire-module-rt args = { } flags = [ ifexists nofail ] }
          { name = libpipewire-module-protocol-native }
          { name = libpipewire-module-client-node }
          { name = libpipewire-module-adapter }
        ]
      '';
      "pipewire/imac-speaker-eq.conf.d/imac-audio.conf".text = eqConfig;
      "wireplumber/wireplumber.conf.d/51-imac-speakers.conf".text = ''
        monitor.alsa.rules = [
          {
            matches = [ { device.name = "alsa_card.pci-0000_00_1f.3" } ]
            actions = { update-props = { device.profile = "output:analog-surround-40+input:analog-stereo" } }
          }
          {
            matches = [ { node.name = "alsa_output.pci-0000_00_1f.3.analog-surround-40" } ]
            actions = { update-props = { media.class = "Audio/Sink/Internal" } }
          }
          {
            matches = [ { node.name = "alsa_output.pci-0000_00_1f.3.analog-stereo" } ]
            actions = { update-props = {
              node.description = "Aux Audio Output"
              node.nick = "Aux Audio Output"
              device.icon-name = "audio-headphones"
            } }
          }
        ]
      '';
    };

    home.file.".local/bin/imac-audio-jack-switch".source = jackSwitch;

    systemd.user.services.imac-speaker-eq = {
      Unit = {
        Description = "iMac 5K speaker tuning (PipeWire filter chain)";
        After = [ "pipewire.service" "wireplumber.service" ];
        BindsTo = [ "pipewire.service" ];
      };
      Service = {
        Type = "simple";
        ExecStartPre = "${waitForSpeaker}";
        ExecStart = "${pkgs.pipewire}/bin/pipewire -c imac-speaker-eq.conf";
        Restart = "on-failure";
        RestartSec = 2;
        Environment = [
          "LV2_PATH=${bankstown}/lib/lv2:${lspPlugins}/lib/lv2"
          "XDG_DATA_DIRS=${bankstown}/share:${lspPlugins}/share"
        ];
      };
      Install.WantedBy = [ "pipewire.service" ];
    };

    systemd.user.services.imac-preferred-audio = {
      Unit = {
        Description = "Prefer Go+Play BT or iMac speakers";
        After = [ "pipewire-pulse.service" "wireplumber.service" ];
        PartOf = [ "pipewire-pulse.service" ];
      };
      Service = {
        ExecStart = "${preferredAudio}";
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = [ "pipewire-pulse.service" ];
    };

    systemd.user.services.imac-audio-jack = {
      Unit = {
        Description = "iMac 5K headphone jack output switching";
        After = [ "pipewire.service" "wireplumber.service" ];
        BindsTo = [ "pipewire.service" ];
      };
      Service = {
        Type = "simple";
        ExecStart = "%h/.local/bin/imac-audio-jack-switch";
        Environment = [
          "PATH=${pkgs.lib.makeBinPath [ pkgs.pulseaudio pkgs.gawk pkgs.coreutils pkgs.gnugrep pkgs.systemd ]}"
        ];
        Restart = "always";
        RestartSec = 2;
      };
      Install.WantedBy = [ "pipewire.service" ];
    };
  };
}
