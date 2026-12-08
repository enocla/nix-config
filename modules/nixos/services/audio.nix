{pkgs, ...}: let
  # PipeWire can deadlock (e.g. after the AX211 reports "Missing completion
  # reports" on a Bluetooth sink), leaving wpctl/pw-cli hanging and no devices
  # listed. Restarting fixes that, but Bluetooth devices that stay connected
  # across the restart only come back with the headset (HFP) profile, so they
  # are disconnected first and reconnected once WirePlumber is up to get A2DP.
  audio-fix = pkgs.writeShellApplication {
    name = "audio-fix";
    runtimeInputs = with pkgs; [bluez coreutils gnugrep pipewire systemd];
    text = ''
      mapfile -t devices < <(
        bluetoothctl devices Connected | while read -r _ mac _; do
          # 0000110b = Audio Sink (A2DP)
          if bluetoothctl info "$mac" | grep -qi '0000110b'; then echo "$mac"; fi
        done
      )

      for mac in "''${devices[@]}"; do
        echo "Disconnecting $mac"
        bluetoothctl disconnect "$mac" >/dev/null || true
      done

      echo "Restarting PipeWire"
      systemctl --user restart pipewire.socket pipewire-pulse.socket pipewire pipewire-pulse wireplumber

      for _ in $(seq 20); do
        timeout 3 pw-cli info 0 >/dev/null 2>&1 && break
        sleep 1
      done
      sleep 2 # let WirePlumber register the Bluetooth A2DP endpoints

      for mac in "''${devices[@]}"; do
        echo "Reconnecting $mac"
        timeout 20 bluetoothctl connect "$mac" >/dev/null || echo "  failed to reconnect $mac" >&2
      done

      timeout 5 wpctl status | sed -n '/^Audio/,/Sources:/p'
    '';
  };

  audio-watchdog = pkgs.writeShellApplication {
    name = "audio-watchdog";
    runtimeInputs = with pkgs; [coreutils pipewire];
    text = ''
      responsive() { timeout 5 pw-cli info 0 >/dev/null 2>&1; }
      if ! responsive; then
        sleep 5
        if ! responsive; then
          echo "PipeWire unresponsive, running audio-fix"
          exec ${audio-fix}/bin/audio-fix
        fi
      fi
    '';
  };
in {
  environment.systemPackages = [audio-fix];

  systemd.user.services.audio-watchdog = {
    description = "Restart PipeWire if it stops responding";
    after = ["pipewire.service" "wireplumber.service"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${audio-watchdog}/bin/audio-watchdog";
    };
  };

  systemd.user.timers.audio-watchdog = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnActiveSec = "2min";
      OnUnitActiveSec = "30s";
    };
  };
}
