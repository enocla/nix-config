{...}: {
  homebrew = {
    enable = true;
    taps = [
    ];

    brews = [
      "sichengchen/tap/apple-calendar-cli"
      "keith/formulae/reminders-cli"
      "r"
      "pandoc"
    ];

    casks = [
      "rstudio"
      "codex"
      "linearmouse"
      "microsoft-teams"
      "microsoft-word"
      "motrix"
      "nordvpn"
      "parsec"
      "bettercmdtab"
      "zed"
      "ardia-browser/tap/ardia"
      "raycast"
      "obsidian"
      "spotify"
      "font-dm-mono"
      "font-maple-mono-nf"
    ];

    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "zap";
    };
  };
}
