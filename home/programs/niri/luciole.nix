{inputs, ...}: {
  imports = [inputs.luciole.homeModules.default];

  # Noctalia renders its live palette into ~/.config/luciole/colors.toml
  # through the user template below ([theme.templates.user.luciole] in
  # home/config/noctalia/config.toml).
  xdg.configFile."noctalia/templates/luciole.toml".source = ../../config/noctalia/templates/luciole.toml;

  programs.luciole = {
    enable = true;
    # modules/nixos/programs.nix installs the package system-wide.
    package = null;
    settings = {
      schema_version = 1;
      browser = {
        # Follow Noctalia's palette and dark/light mode from colors.toml.
        color_scheme = "auto";
        # Match Noctalia's [shell] corner_radius_scale.
        corner_radius_scale = 1.3;
      };
    };
  };
}
