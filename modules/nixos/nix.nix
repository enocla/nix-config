{inputs, ...}: {
  imports = [inputs.determinate.nixosModules.default];

  nix = {
    settings = {
      experimental-features = ["nix-command" "flakes"];
      # Prebuilt rex-rune (flake input); see its docs/nix.md.
      extra-substituters = ["https://rex-rune.cachix.org"];
      extra-trusted-public-keys = ["rex-rune.cachix.org-1:a4YAUumUdnqntmKL5x1x7tg5v6JQ7Th2S8oBIZlO71E="];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
    optimise.automatic = true;
  };
}
