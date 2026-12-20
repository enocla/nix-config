{
  config,
  inputs,
  lib,
  pkgs,
  theme,
  ...
}: let
  c = theme.colors;
  rex = pkgs.callPackage ../../../../pkgs/rex {};
  rex-rune = inputs.rex-rune.packages.${pkgs.stdenv.hostPlatform.system}.default;
  jq = lib.getExe pkgs.jq;

  # Chrome and terminal palette from lib/theme.nix, matching kitty.conf.
  themeFile = ''
    name = "Nix Theme"
    appearance = "dark"
    ground = "${c.base}"
    ink = "${c.text}"
    accent = "${c.rosewater}"
    accent2 = "${c.lavender}"
    on_accent = "${c.crust}"
    card = "${c.surface0}"
    sidebar = "${c.mantle}"
    popover = "${c.surface0}"
    surface_raised = "${c.surface1}"
    muted = "${c.subtext0}"
    live = "${c.green}"
    warning = "${c.yellow}"
    danger = "${c.red}"
    terminal_selection = "${c.surface2}"
    border_subtle = "${c.surface0}"
    border_strong = "${c.overlay1}"

    [terminal]
    background = "${c.base}"
    foreground = "${c.text}"
    cursor = "${c.rosewater}"
    cursor_text = "${c.crust}"
    selection_background = "${c.surface2}"
    ansi = [
      "${c.surface1}", "${c.red}", "${c.green}", "${c.yellow}",
      "${c.blue}", "${c.pink}", "${c.sapphire}", "${c.subtext1}",
      "${c.surface2}", "${c.red}", "${c.green}", "${c.yellow}",
      "${c.blue}", "${c.pink}", "${c.sapphire}", "${c.subtext0}",
    ]
  '';

  # Merged into workspace.json on every switch. The app rewrites that file
  # (saved hosts, window size, sessions), so it cannot be a store symlink.
  settings = {
    font_family = theme.ui.monospaceFontFamily;
    # SF Symbols glyphs in the starship prompt (kitty finds them via fontconfig).
    font_fallbacks = ["SF Pro Text"];
    # Rex Rune draws a point larger than kitty; 11 here matches kitty's 12.
    font_size = 11;
    font_size_unit = "pt";

    chrome_theme = "custom:nix-theme";
    match_system_appearance = false;
    terminal_theme = "follow_chrome";
    terminal_theme_chosen = true;

    # kitty: tab_bar_edge top, window_padding_width 0.
    vertical_tabs = false;
    tabs_by_state = false;
    pane_density = "compact";
    pane_padding = 0;

    interface = {
      background_opacity = 0.95;
      background_blur = 24;
      pane_padding_vertical = 0;
      tab_numbers = true;
      close_confirm = "if_program";
    };

    terminal = {
      cursor_style = "underline";
      copy_on_selection = true;
      font = {
        # Matches kitty's modify_font cell_height 172% (measured row pitch).
        line_height = 58;
        ligatures = false;
      };
    };
  };

  # keyd swaps Ctrl and Super on Linux: physical Cmd arrives as Ctrl and
  # physical Ctrl arrives as Super (modules/nixos/services/keyd.nix). As in
  # kitty, undo the swap inside the terminal so programs see the physical
  # modifier, then put the macOS-style Cmd shortcuts on top.
  swapKeys =
    lib.stringToCharacters "abcdefghijklmnopqrstuvwxyz0123456789"
    ++ ["`" "-" "=" "[" "]" "\\" ";" "'" "," "." "/"]
    ++ ["space" "enter" "tab" "backspace" "delete" "escape" "insert" "home" "end" "pageup" "pagedown" "up" "down" "left" "right"]
    ++ map (n: "f${toString n}") (lib.range 1 12);
  # keyd already turns Option/Cmd+arrows into Ctrl+arrows, Home/End and
  # Ctrl+Home/End. Those Ctrl chords must reach the terminal unchanged.
  navigationKeys = ["up" "down" "left" "right" "home" "end" "pageup" "pagedown"];
  swapMods = ["" "shift+" "alt+" "alt+shift+"];

  sendKey = key: {
    action = "pane.send_key";
    args = {inherit key;};
  };
  act = action: {inherit action;};
  actArgs = action: args: {inherit action args;};

  modifierSwap = lib.listToAttrs (lib.concatMap (mods:
      lib.concatMap (key:
        [(lib.nameValuePair "super+${mods}${key}" (sendKey "ctrl+${mods}${key}"))]
        ++ lib.optional (!lib.elem key navigationKeys)
        (lib.nameValuePair "ctrl+${mods}${key}" (sendKey "super+${mods}${key}")))
      swapKeys)
    swapMods);

  # Rex Rune's own defaults sit on Ctrl+Shift (physical Cmd+Shift); keep them.
  keepDefaults = lib.genAttrs [
    "ctrl+shift+p" # Commands
    "ctrl+shift+d" # split right
    "ctrl+alt+d" # split down
    "ctrl+shift+enter" # zoom pane
    "ctrl+shift+space" # pane actions
    "ctrl+shift+b" # sidebar
    "ctrl+alt+shift+t" # toolbar
    "ctrl+shift+c"
    "ctrl+shift+v"
    "ctrl+shift+x" # copy mode
    "ctrl+shift+f" # search
    "ctrl+shift+r" # reconnect pane
    "ctrl+shift+tab"
    "ctrl+tab"
    "ctrl+,"
  ] (_: null);

  # kitty.conf's Cmd shortcuts.
  cmdShortcuts =
    {
      # Tabs
      "ctrl+t" = act "client.tab.new";
      "ctrl+shift+n" = act "client.tab.new";
      "ctrl+shift+t" = act "client.tab.new";
      "ctrl+w" = act "client.tab.close";
      "ctrl+shift+[" = act "client.tab.previous";
      "ctrl+shift+]" = act "client.tab.next";
      "ctrl+alt+left" = act "client.tab.previous";
      "ctrl+alt+right" = act "client.tab.next";
      "ctrl+shift+i" = act "client.tab.rename";

      # Windows: kitty's new_window is a split, new_os_window a new session.
      "ctrl+enter" = actArgs "pane.split" {direction = "best_fit";};
      # Like kitty close_window: the pane, or the tab when it is the last pane.
      "ctrl+shift+w" = act "client.close";
      "ctrl+n" = act "session.new";
      # Cmd+K clears, as in kitty; the session switcher moves to Cmd+Shift+K.
      "ctrl+shift+k" = act "session.switch";

      # Clipboard, search, fonts
      "ctrl+c" = act "pane.copy";
      "ctrl+v" = act "pane.paste";
      "ctrl+a" = act "pane.select_all";
      "ctrl+f" = act "client.search";
      "ctrl+g" = act "client.search.next";
      "ctrl+shift+g" = act "client.search.previous";
      "ctrl+=" = act "client.font.increase";
      "ctrl+shift+=" = act "client.font.increase";
      "ctrl+-" = act "client.font.decrease";
      "ctrl+shift+-" = act "client.font.decrease";
      "ctrl+0" = act "client.font.reset";

      # Clearing and scrolling
      "ctrl+k" = act "pane.clear";
      "ctrl+alt+k" = act "pane.clear";
      "ctrl+l" = sendKey "ctrl+l";
      "ctrl+alt+r" = act "pane.reset";
      "ctrl+home" = actArgs "pane.scroll" {lines = -1000000;};
      "ctrl+end" = actArgs "pane.scroll" {lines = 1000000;};
      "ctrl+pageup" = actArgs "pane.scroll" {lines = -40;};
      "ctrl+pagedown" = actArgs "pane.scroll" {lines = 40;};

      # keyd sends Option+Backspace as Ctrl+Backspace and Cmd+Backspace as
      # Shift+Home, Backspace. Give the shell the usual terminal codes.
      "ctrl+backspace" = sendKey "alt+backspace";
      "shift+home" = sendKey "ctrl+u";
    }
    // lib.listToAttrs (map (n:
        lib.nameValuePair "ctrl+${toString n}" (actArgs "client.tab.goto" {index = n;}))
      (lib.range 1 9));

  bindings = lib.filterAttrs (_: v: v != null) (modifierSwap // keepDefaults // cmdShortcuts);
  shortcuts = {
    shortcuts = lib.mapAttrsToList (keys: binding: {inherit keys;} // binding) bindings;
  };
in {
  home.packages = [rex rex-rune];

  xdg.configFile."rex-rune/themes/nix-theme.toml".text = themeFile;
  # Rex Rune never writes shortcuts.json, so it can be managed outright.
  xdg.configFile."rex-rune/shortcuts.json".text = builtins.toJSON shortcuts;

  home.activation.rexRuneSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
    workspace="${config.xdg.configHome}/rex-rune/workspace.json"
    mkdir -p "$(dirname "$workspace")"
    tmp="$(mktemp "$workspace.XXXXXX")"
    if [ -s "$workspace" ] && ${jq} -e 'type == "object"' "$workspace" >/dev/null 2>&1; then
      ${jq} --argjson nix ${lib.escapeShellArg (builtins.toJSON settings)} '. * $nix' "$workspace" > "$tmp"
    else
      ${jq} -n --argjson nix ${lib.escapeShellArg (builtins.toJSON settings)} '$nix' > "$tmp"
    fi
    run mv "$tmp" "$workspace"
    rm -f "$tmp"
  '';

  # Rex Rune only attaches to a Rex server, so run one per login. It starts
  # with the graphical session so its shells inherit WAYLAND_DISPLAY.
  systemd.user.services.rex = {
    Unit = {
      Description = "Rex terminal server";
      After = ["graphical-session.target"];
      # Restarting the server ends every running program in its sessions.
      X-RestartIfChanged = false;
    };
    Service = {
      ExecStart = "${lib.getExe rex} server run";
      # Rex starts $SHELL (kitty used fish; the login shell is bash).
      Environment = ["SHELL=${lib.getExe pkgs.fish}"];
      # SIGTERM lets the server save its sessions before its children go.
      KillMode = "mixed";
      Restart = "on-failure";
    };
    Install.WantedBy = ["graphical-session.target"];
  };
}
