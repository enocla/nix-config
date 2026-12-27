{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (import ../../../pkgs {inherit pkgs;}) enquadre;
  screenshotDir = "Pictures/Screenshots";
  videoDir = "Videos";
  enquadreSettings = pkgs.writeText "enquadre-settings.txt" ''
    folder ~/${screenshotDir}
    ask-save off
  '';

  # Reveal screenshots and recordings in Luciole when their notifications are clicked.
  captureNotify = pkgs.writeShellApplication {
    name = "capture-notify";
    runtimeInputs = [pkgs.inotify-tools pkgs.libnotify pkgs.glib pkgs.coreutils];
    text = ''
      screenshots="$HOME/${screenshotDir}"
      videos="$HOME/${videoDir}"
      mkdir -p "$screenshots" "$videos"

      file_uri() {
        local LC_ALL=C s="$1" out="" c i
        for ((i = 0; i < ''${#s}; i++)); do
          c="''${s:i:1}"
          case "$c" in
            [a-zA-Z0-9/._~-]) out+="$c" ;;
            *) printf -v c '%%%02X' "'$c"; out+="$c" ;;
          esac
        done
        printf 'file://%s' "$out"
      }

      # Ask the session's file manager (Luciole, D-Bus activated) to open the
      # folder with the file selected. Luciole then runs in its own D-Bus
      # service instead of as a child of this watcher.
      reveal() {
        gdbus call --session --dest org.freedesktop.FileManager1 \
          --object-path /org/freedesktop/FileManager1 \
          --method org.freedesktop.FileManager1.ShowItems \
          "['$(file_uri "$1")']" "" >/dev/null
      }

      notify() {
        local action
        # --wait blocks until the toast is clicked or closed; cap it so
        # unattended toasts do not leave processes behind.
        action="$(timeout 1h notify-send --app-name=Captures --icon="$3" \
          --action=default=Show --wait "$1" "$2" </dev/null || true)"
        if [ "$action" = default ]; then
          reveal "$2" || true
        fi
      }

      inotifywait -m -q -e close_write -e moved_to --format '%w%f' "$screenshots" "$videos" |
        while IFS= read -r file; do
          case "$file" in
            "$screenshots"/*.png|"$screenshots"/*.jpg|"$screenshots"/*.webp)
              notify "Screenshot saved" "$file" "$file" & ;;
            "$videos"/recording_*.webm) notify "Recording saved" "$file" video-x-generic & ;;
          esac
        done
    '';
  };

  screenRecorder = pkgs.callPackage ../../../pkgs/noctalia-screen-recorder {
    src = inputs.noctalia-plugins;
  };

  # Enquadre's Wayland overlay captures outputs and regions. Ask Niri for the
  # selected window's pixels and open them in the same editor.
  captureWindow = pkgs.writeShellApplication {
    name = "enquadre-window";
    runtimeInputs = [enquadre pkgs.niri pkgs.jq pkgs.coreutils pkgs.diffutils];
    text = ''
      id="$(niri msg --json pick-window | jq -r '.id // empty')"
      # Escape or a click outside any window cancels.
      [ -n "$id" ] || exit 0

      tmp="$(mktemp -d)"
      trap 'rm -rf "$tmp"' EXIT
      png="$tmp/Window.png"
      niri msg action screenshot-window --id "$id" --path "$png"

      # Niri writes asynchronously. Wait for the final PNG IEND chunk.
      for _ in $(seq 100); do
        if [ -f "$png" ] && tail -c 12 "$png" | cmp -s - <(printf '\000\000\000\000IEND\256\102\140\202'); then
          Enquadre -- "$png"
          exit
        fi
        sleep 0.1
      done
      echo "enquadre-window: Niri did not finish writing the screenshot" >&2
      exit 1
    '';
  };
in {
  # Region picker for the screen_recorder plugin.
  home.packages = [pkgs.slurp enquadre captureWindow];

  # Enquadre rewrites settings.txt when saving, so seed a writable file once.
  home.activation.enquadreSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
    settings=${lib.escapeShellArg "${config.xdg.configHome}/Enquadre/settings.txt"}
    if [[ ! -e "$settings" && ! -L "$settings" ]]; then
      run mkdir -p "$(dirname "$settings")"
      run install -m 600 ${enquadreSettings} "$settings"
    fi
  '';

  xdg.dataFile."noctalia/plugins/screen_recorder".source = screenRecorder;

  systemd.user.services.enquadre = {
    Unit = {
      Description = "Enquadre screenshot tray";
      PartOf = ["graphical-session.target"];
      After = ["graphical-session.target"];
    };
    Service.ExecStart = lib.getExe enquadre;
    Install.WantedBy = ["graphical-session.target"];
  };

  systemd.user.services.capture-notify = {
    Unit = {
      Description = "Clickable notifications for saved screenshots and recordings";
      PartOf = ["graphical-session.target"];
      After = ["graphical-session.target"];
    };
    Service = {
      ExecStart = lib.getExe captureNotify;
      Restart = "always";
      RestartSec = 1;
    };
    Install.WantedBy = ["graphical-session.target"];
  };
}
