{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    google-chrome
    iina
    nowplaying-cli
    pinentry_mac
    prismlauncher
    shottr
    switchaudio-osx
  ];
}
