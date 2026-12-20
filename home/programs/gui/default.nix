{
  lib,
  host,
  ...
}: {
  # Rex Rune is the main terminal on Linux; kitty stays installed for quick
  # popups (waybar, btop) that should die with their window. Ghostty remains
  # available as an optional module for hosts that explicitly import ./ghostty.
  imports =
    [
      ./kitty
      ./vicinae
    ]
    ++ lib.optionals (lib.hasSuffix "-linux" host.system) [
      ./kde
      ./rex-rune
    ];
}
