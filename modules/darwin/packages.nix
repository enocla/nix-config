{pkgs, ...}: let
  inherit (import ../../pkgs {inherit pkgs;}) enquadre;
in {
  environment.systemPackages = with pkgs; [
    enquadre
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
