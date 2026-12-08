{
  lib,
  host,
  ...
}: {
  # Kitty is the active terminal. Ghostty remains available as an optional
  # module for hosts that explicitly import ./ghostty.
  imports =
    [
      ./kitty
      ./vicinae
    ]
    ++ lib.optionals (lib.hasSuffix "-linux" host.system) [
      ./kde
    ];
}
