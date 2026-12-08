{pkgs, ...}: let
  # Sunbird (https://github.com/sunbird-tools/sunbird) installs and updates
  # Discord Phoenix and its loader itself under ~/.local, so Nix only provides
  # the runtime libraries and the installer command.
  sunbird-install = pkgs.writeShellApplication {
    name = "sunbird-install";
    runtimeInputs = with pkgs; [brotli coreutils curl gawk gnugrep gnused gnutar gzip];
    text = ''
      curl -fsSL https://assets.sunbird.tools/plugins/install-discord.sh | sh -s -- "$@"
    '';
  };
in {
  environment.systemPackages = [sunbird-install];

  # The prebuilt Discord Phoenix binary and its CEF modules resolve these
  # through nix-ld (merged with the list in programs.nix).
  programs.nix-ld.libraries = with pkgs; [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    libdrm
    libgbm
    libGL
    libpulseaudio
    libva
    libxkbcommon
    nspr
    nss
    pango
    pipewire
    systemd
    vulkan-loader
    wayland
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxrandr
    libxshmfence
    libxtst
  ];
}
