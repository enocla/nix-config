{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    google-chrome
    iina
    maple-mono.NF
    maple-mono.Normal-NF-CN
    nowplaying-cli
    pinentry_mac
    prismlauncher
    shottr
    switchaudio-osx
  ];
}
