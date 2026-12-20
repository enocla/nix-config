{
  config,
  host,
  inputs,
  lib,
  pkgs,
  theme,
  ...
}: let
  c = theme.colors;
  # Fixed workspaces, top to bottom. Named workspaces persist while empty, so
  # niri never reaps or renumbers them; the bar shows these names.
  workspaceNames = ["I" "II" "III" "IV" "V" "VI" "VII" "VIII" "IX"];
  inherit (theme.ui) cornerRadius;
  noctaliaSession = pkgs.writeShellApplication {
    name = "noctalia-session";
    runtimeInputs = [config.programs.noctalia.package pkgs.matugen pkgs.pywal pkgs.coreutils];
    text = ''
      exec noctalia --daemon
    '';
  };
  inherit (theme.ui) sunLocation;
  # 3000562427 compares whole hours (`hour <= daystarttime` is still night), so
  # -30 minutes makes it switch on the hour closest to sunrise and sunset.
  sunOffsetMinutes = {
    day = -30;
    night = -30;
  };
  withOffset = event: minutes:
    if minutes < 0
    then "${event}${toString minutes}m"
    else "${event}+${toString minutes}m";
  # Keeps Noctalia's colors on ~/Pictures/{day,night}.webp in step with the wallpaper.
  daynightWallpaper = pkgs.writers.writePython3Bin "daynight-wallpaper" {
    flakeIgnore = ["E501" "W503"];
  } (builtins.readFile ./daynight-wallpaper.py);
  linuxWallpaperEngine = inputs.linux-wallpaperengine.packages.${pkgs.stdenv.hostPlatform.system}.default;
  niriWallpaperEngine = pkgs.writeShellApplication {
    name = "niri-wallpaperengine";
    runtimeInputs = [pkgs.niri pkgs.jq pkgs.coreutils];
    text = ''
      names=()
      for _ in 1 2 3 4 5; do
        outputs="$(niri msg --json outputs 2>/dev/null || true)"
        mapfile -t names < <(jq -r 'to_entries[] | select(.value.current_mode != null) | .key' <<<"$outputs" 2>/dev/null)
        [ "''${#names[@]}" -gt 0 ] && break
        sleep 1
      done

      if [ "''${#names[@]}" -eq 0 ]; then
        echo "niri-wallpaperengine: no connected outputs" >&2
        exit 1
      fi

      args=()
      for name in "''${names[@]}"; do
        args+=(--scaling fill --screen-root "$name" --bg "${theme.ui.wallpaperEngineId}")
      done

      exec ${lib.getExe linuxWallpaperEngine} --layer background --silent --no-audio-processing --fps 20 \
        --location=${toString sunLocation.latitude},${toString sunLocation.longitude} \
        --set-property daystarttime=${withOffset "sunrise" sunOffsetMinutes.day} \
        --set-property nightstarttime=${withOffset "sunset" sunOffsetMinutes.night} \
        "''${args[@]}"
    '';
  };
in {
  systemd.user.services.daynight-wallpaper = {
    Unit = {
      Description = "Switch Noctalia between day and night wallpapers with linux-wallpaperengine";
      PartOf = ["graphical-session.target"];
      After = ["graphical-session.target"];
    };
    Service = {
      Environment = ["PATH=${lib.makeBinPath [config.programs.noctalia.package]}"];
      ExecStart = lib.escapeShellArgs [
        (lib.getExe daynightWallpaper)
        "--latitude=${toString sunLocation.latitude}"
        "--longitude=${toString sunLocation.longitude}"
        "--day-offset=${toString sunOffsetMinutes.day}"
        "--night-offset=${toString sunOffsetMinutes.night}"
        "--day=${config.home.homeDirectory}/Pictures/day.webp"
        "--night=${config.home.homeDirectory}/Pictures/night.webp"
      ];
      Type = "oneshot";
      # Noctalia may still be starting at login.
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = ["graphical-session.target"];
  };
  # The wallpaper compares whole hours, so day/night can only flip on the hour.
  # Calendar timers also fire right after resuming if an hour passed while suspended.
  systemd.user.timers.daynight-wallpaper = {
    Unit = {
      Description = "Check Noctalia's day/night wallpaper on the hour";
      PartOf = ["graphical-session.target"];
    };
    Timer = {
      OnCalendar = "*-*-* *:00:00";
      AccuracySec = "1s";
    };
    Install.WantedBy = ["graphical-session.target"];
  };

  xdg.configFile."niri/config-nix.kdl".text = ''
    window-rule {
      geometry-corner-radius ${toString cornerRadius}
      clip-to-geometry true
    }
  '';
  xdg.configFile."niri/config.kdl".text = ''
        include "./config-nix.kdl"

        input {
          keyboard {
            xkb {
              layout "us"
            }
            repeat-delay 250
            repeat-rate 33
          }
          touchpad {
            tap
            natural-scroll
          }
          mouse {
            accel-profile "flat"
          }
          trackpoint {
            accel-profile "flat"
          }
          warp-mouse-to-focus
        }

        environment {
          XDG_CURRENT_DESKTOP "niri"
          QT_QPA_PLATFORM "wayland"
          ELECTRON_OZONE_PLATFORM_HINT "auto"
          QT_QPA_PLATFORMTHEME "gtk3"
          QT_QPA_PLATFORMTHEME_QT6 "gtk3"
        }

        output "eDP-1" {
          mode "1920x1080@60"
          scale 1
          transform "normal"
        }

        layout {
          gaps 8
          always-center-single-column
          background-color "transparent"
          center-focused-column "never"
          preset-column-widths {
            proportion 0.33333
            proportion 0.5
            proportion 0.66667
            proportion 0.83
            proportion 1.0
          }
          default-column-width { proportion 0.5; }
          focus-ring {
            width 3
            active-color "${c.mauve}"
            inactive-color "${c.surface1}"
          }
          border {
            off
          }
          shadow {
            off
          }
        }

        // Niri drops empty unnamed workspaces and renumbers the rest, so the fixed
        // workspaces are named. A config reload adds new names in reverse order;
        // a fresh niri session creates them in declaration order.
    ${lib.concatMapStrings (n: "    workspace \"${n}\"\n") workspaceNames}
        spawn-at-startup "${noctaliaSession}/bin/noctalia-session"
        // Noctalia only extracts colors; linux-wallpaperengine draws the background.
        spawn-at-startup "${niriWallpaperEngine}/bin/niri-wallpaperengine"

        hotkey-overlay {
          skip-at-startup
        }
        prefer-no-csd

        // Niri built-in switcher, including windows of the current application.
        // Defining binds here disables the Alt+Tab defaults.
        // keyd swaps Ctrl and Super: physical Cmd emits Ctrl, physical Ctrl
        // emits Super (Mod). macOS Cmd shortcuts are therefore bound on Ctrl.
        // keyd sends physical Cmd+Tab and Cmd+` as Ctrl+F17/F18 so Ctrl+Tab
        // stays free for application tabs.
        recent-windows {
          highlight {
            active-color "${c.mauve}"
            urgent-color "${c.red}"
            padding 24
            corner-radius ${toString cornerRadius}
          }
          // Default is 480; smaller previews fit several per row in the grid.
          previews {
            max-height 300
          }
          binds {
            Ctrl+XF86Launch8 { next-window; }
            Ctrl+Shift+XF86Launch8 { previous-window; }
            Ctrl+XF86Launch9 { next-window filter="app-id"; }
            Ctrl+Shift+XF86Launch9 { previous-window filter="app-id"; }
          }
        }

        screenshot-path "~/Pictures/Screenshots/Screenshot from %Y-%m-%d %H-%M-%S.png"

        layer-rule {
          match namespace="^noctalia-backdrop"
          place-within-backdrop true
        }
        layer-rule {
          // linux-wallpaperengine uses the background layer on niri so the
          // wallpaper stays behind the workspace backdrop in the overview.
          match namespace="^linux-wallpaperengine$"
          place-within-backdrop true
        }
        layer-rule {
          match namespace="^noctalia-(background|launcher-overlay|dock)-.*$"
          background-effect {
            xray false
          }
        }

        window-rule {
          clip-to-geometry true
          draw-border-with-background false
          background-effect {
            blur true
          }
        }

        // MCSR: waywall overlay coordinates (home/config/waywall/init.lua)
        // assume it is fullscreen at 3840x2160.
        window-rule {
          match app-id="^waywall$"
          open-fullscreen true
        }
        debug {
          honor-xdg-activation-with-invalid-serial
        }

        binds {
          // Keep compositor helpers on Hyper so Cmd shortcuts reach applications.
          Mod+Ctrl+Alt+Slash { show-hotkey-overlay; }
          Mod+Ctrl+Alt+Shift+O hotkey-overlay-title=null { spawn "obsidian"; }
          Mod+Ctrl+Alt+Shift+C hotkey-overlay-title=null { spawn "rex-rune"; }
          Mod+Ctrl+Alt+Shift+D hotkey-overlay-title=null { spawn-sh "labwc -s sfwbar"; }
          Mod+Ctrl+Alt+N hotkey-overlay-title="Files" { spawn "luciole"; }
          Mod+Ctrl+Alt+Backslash hotkey-overlay-title="Markraft" { spawn "${host.homeDirectory}/Developer/markraft/target/release/markraft-app" "--toggle"; }

          // Noctalia replaces DMS as the panel, launcher, and settings shell.
          Mod+Ctrl+Alt+B { spawn "noctalia" "msg" "panel-toggle" "wallpaper"; }
          Mod+Ctrl+Alt+P { spawn "noctalia" "msg" "panel-toggle" "launcher"; }
          Mod+Ctrl+Alt+Comma { spawn "noctalia" "msg" "settings-toggle"; }

          // Keep the existing Vicinae integration available alongside Noctalia.
          Ctrl+Space hotkey-overlay-title="Application Launcher" { spawn "vicinae" "toggle"; }
          Mod+E hotkey-overlay-title="Clipboard History" {
            spawn "vicinae" "deeplink" "vicinae://launch/clipboard/history?toggle=true";
          }

          // macOS system shortcuts (physical Cmd = Ctrl, physical Ctrl = Mod).
          Mod+Ctrl+Q repeat=false hotkey-overlay-title="Lock Screen" { spawn "noctalia" "msg" "session" "lock"; }
          Mod+Ctrl+Space repeat=false hotkey-overlay-title="Emoji and Symbols" { spawn "noctalia" "msg" "panel-toggle" "launcher" "/emo"; }
          Mod+Ctrl+F repeat=false { fullscreen-window; }
          Ctrl+Shift+Q repeat=false hotkey-overlay-title="Log Out (Confirm)" { quit; }
          Ctrl+Alt+Escape repeat=false hotkey-overlay-title="Process Manager" { spawn "kitty" "-e" "btop"; }
          Ctrl+Alt+D repeat=false hotkey-overlay-title="Toggle Dock" { spawn "noctalia" "msg" "dock-toggle"; }
          // Noctalia captures save as WebP (config.toml [shell.screenshot]);
          // Niri's own screenshot actions can only write PNG.
          Ctrl+Shift+3 repeat=false hotkey-overlay-title="Screenshot Screen" { spawn "noctalia" "msg" "screenshot-fullscreen"; }
          Ctrl+Shift+4 repeat=false hotkey-overlay-title="Screenshot Selection" { spawn "noctalia" "msg" "screenshot-region"; }
          // Noctalia's region selector replaces the macOS screenshot toolbar.
          Ctrl+Shift+5 repeat=false hotkey-overlay-title="Screenshot Chooser" { spawn "noctalia" "msg" "screenshot-region"; }
          Mod+Ctrl+Shift+3 repeat=false hotkey-overlay-title="Copy Screenshot Screen" {
            spawn "noctalia" "msg" "screenshot-fullscreen" "--no-save-to-file" "--copy-to-clipboard";
          }
          Mod+Ctrl+Shift+4 repeat=false hotkey-overlay-title="Copy Screenshot Selection" {
            spawn "noctalia" "msg" "screenshot-region" "--no-save-to-file" "--copy-to-clipboard";
          }

          // Existing terminal and Paneru-style bindings.
          Mod+Ctrl+Alt+Return hotkey-overlay-title="Terminal" { spawn "rex-rune"; }
          Mod+Ctrl+Alt+R hotkey-overlay-title="Screenshot" { spawn-sh "noctalia msg screenshot-region"; }
          // Click a window to screenshot it (Escape cancels). See captures.nix.
          Mod+Ctrl+Alt+X repeat=false hotkey-overlay-title="Screenshot Window" { spawn "capture-window"; }
          // First press picks a region with slurp and starts recording; second press stops.
          Mod+Ctrl+Alt+V repeat=false hotkey-overlay-title="Toggle Region Recording" {
            spawn "noctalia" "msg" "plugin" "noctalia/screen_recorder:service" "all" "toggle" "region";
          }
          Mod+Ctrl+Alt+H { focus-column-left; }
          Mod+Ctrl+Alt+Q { focus-column-left; }
          Mod+Ctrl+Alt+J { focus-window-down; }
          Mod+Ctrl+Alt+K { focus-window-up; }
          Mod+Ctrl+Alt+S { focus-window-down; }
          Mod+Ctrl+Alt+W { focus-window-up; }
          Mod+Ctrl+Alt+L { focus-column-right; }
          Mod+Ctrl+Alt+E { focus-column-right; }
          Mod+Ctrl+Alt+Left { move-column-left; }
          Mod+Ctrl+Alt+Right { move-column-right; }
          Mod+Ctrl+Alt+Up { move-window-up; }
          Mod+Ctrl+Alt+Down { move-window-down; }
          Mod+Ctrl+Alt+A { move-window-up; }
          Mod+Ctrl+Alt+D { move-window-down; }
          Mod+Ctrl+Alt+Shift+Up { move-column-to-monitor-up; }
          Mod+Ctrl+Alt+Shift+Down { move-column-to-monitor-down; }
          // Match the explicit Option shortcuts in Diamond's Paneru config.
          Alt+C { center-column; }
          Alt+F { maximize-column; }
          Alt+R { switch-preset-column-width; }
          Alt+BracketLeft { consume-or-expel-window-left; }
          Alt+BracketRight { consume-or-expel-window-right; }
          // Option + wheel walks columns. Niri consumes the tick before the
          // focused window sees it, and the direction is already naturalized for
          // the mouse (no natural-scroll), so up is left and down is right.
          Alt+WheelScrollUp { focus-column-left; }
          Alt+WheelScrollDown { focus-column-right; }
          Mod+Ctrl+Alt+C { center-column; }
          // Hyper+F is Hex dictation (tap to start, tap again to paste); Option+F still maximizes.
          Mod+Ctrl+Alt+F repeat=false hotkey-overlay-title="Dictation" { spawn "${lib.getExe config.programs.hex.package}" "dictation" "toggle"; }
          Mod+Ctrl+Alt+Shift+R { switch-preset-column-width; }
          Mod+Ctrl+Alt+Equal { set-column-width "+10%"; }
          Mod+Ctrl+Alt+Minus { set-column-width "-10%"; }
          Mod+Ctrl+Alt+BracketLeft { consume-or-expel-window-left; }
          Mod+Ctrl+Alt+BracketRight { consume-or-expel-window-right; }
          Mod+Ctrl+Alt+Escape { toggle-window-floating; }

          Mod+Ctrl+Alt+Home { focus-column-first; }
          Mod+Ctrl+Alt+End { focus-column-last; }
          Mod+Ctrl+Alt+Shift+Home { move-column-to-first; }
          Mod+Ctrl+Alt+Shift+End { move-column-to-last; }
          Mod+Ctrl+Alt+Shift+H { focus-monitor-left; }
          Mod+Ctrl+Alt+Shift+J { focus-monitor-down; }
          Mod+Ctrl+Alt+Shift+K { focus-monitor-up; }
          Mod+Ctrl+Alt+Shift+L { focus-monitor-right; }

          // Physical Ctrl+arrows switch spaces. Niri arranges spaces vertically.
          Mod+Left { focus-workspace-up; }
          Mod+Right { focus-workspace-down; }
          Mod+Shift+Left { move-window-to-workspace-up; }
          Mod+Shift+Right { move-window-to-workspace-down; }
          Mod+Up repeat=false hotkey-overlay-title="Mission Control" { toggle-overview; }

          // Physical Ctrl+1..9 switch spaces; Cmd+1..9 (Ctrl) reach applications.
    ${lib.concatImapStrings (i: n: "      Mod+${toString i} { focus-workspace \"${n}\"; }\n") workspaceNames}
    ${lib.concatImapStrings (i: n: "      Mod+Shift+${toString i} { move-window-to-workspace \"${n}\"; }\n") workspaceNames}
          // Hyper+1..9 focus the matching column on the current workspace.
          Mod+Ctrl+Alt+1 { focus-column 1; }
          Mod+Ctrl+Alt+2 { focus-column 2; }
          Mod+Ctrl+Alt+3 { focus-column 3; }
          Mod+Ctrl+Alt+4 { focus-column 4; }
          Mod+Ctrl+Alt+5 { focus-column 5; }
          Mod+Ctrl+Alt+6 { focus-column 6; }
          Mod+Ctrl+Alt+7 { focus-column 7; }
          Mod+Ctrl+Alt+8 { focus-column 8; }
          Mod+Ctrl+Alt+9 { focus-column 9; }

          XF86AudioRaiseVolume allow-when-locked=true { spawn-sh "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.05+ -l 1.0"; }
          XF86AudioLowerVolume allow-when-locked=true { spawn-sh "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.05-"; }
          XF86AudioMute allow-when-locked=true { spawn-sh "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"; }
          XF86AudioMicMute allow-when-locked=true { spawn-sh "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"; }
          XF86AudioPlay allow-when-locked=true { spawn-sh "playerctl play-pause"; }
          XF86AudioStop allow-when-locked=true { spawn-sh "playerctl stop"; }
          XF86AudioPrev allow-when-locked=true { spawn-sh "playerctl previous"; }
          XF86AudioNext allow-when-locked=true { spawn-sh "playerctl next"; }
          XF86MonBrightnessUp allow-when-locked=true { spawn "brightnessctl" "--class=backlight" "set" "+5%"; }
          XF86MonBrightnessDown allow-when-locked=true { spawn "brightnessctl" "--class=backlight" "set" "5%-"; }
        }
  '';
}
