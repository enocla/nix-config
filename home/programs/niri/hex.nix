{inputs, ...}: {
  imports = [inputs.hex.homeManagerModules.default];

  # Local voice dictation; runs `hex service` as a user unit with the session.
  programs.hex = {
    enable = true;
    autostart = true;
  };
}
