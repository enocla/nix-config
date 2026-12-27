{pkgs, ...}: let
  inherit (import ../../pkgs {inherit pkgs;}) enquadre;
in {
  environment.systemPackages = with pkgs; [
    enquadre
    google-chrome
    iina
    nowplaying-cli
    pinentry_mac
    prismlauncher
    shottr
    switchaudio-osx
  ];
}
