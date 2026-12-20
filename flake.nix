{
  description = "Nix configurations for Diamond and Bort";

  inputs = {
    # Shared package set
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # System, home, and secrets management
    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/*";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    helium-flake = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # macOS desktop
    darwin-custom-icons.url = "github:ryanccn/nix-darwin-custom-icons";

    paneru = {
      url = "github:karinushka/paneru";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        # IMPORTANT: To ensure compatibility with the latest Firefox version, use nixpkgs-unstable.
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    # Linux desktop and device integration
    # Preserve upstream package sets for binary/cache compatibility; do not
    # add follows here without checking the affected package builds.
    noctalia.url = "github:noctalia-dev/noctalia/cachix";
    # Source for the patched screen_recorder plugin (pkgs/noctalia-screen-recorder).
    noctalia-plugins = {
      url = "github:noctalia-dev/official-plugins";
      flake = false;
    };

    tether = {
      url = "github:zackb/tether";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    vicinae = {
      url = "github:vicinaehq/vicinae/v0.29.0";
      # Keep upstream's toolchain pin: newer nixpkgs builds numen with GCC 16,
      # while this Vicinae release links with GCC 15 (missing GLIBCXX_3.4.36).
      inputs.nixpkgs.url = "github:NixOS/nixpkgs/83199d0d373dd3ac2b9a1996b1d0263f76ab7a4c";
    };

    luciole = {
      url = "github:noctalia-dev/luciole";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Fork with sunrise/sunset properties and PulseAudio hang fixes
    linux-wallpaperengine = {
      url = "github:enocla/linux-wallpaperengine";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Applications
    # These inputs intentionally retain their upstream package-set pins.
    hex.url = "github:anomalyco/hex";

    # Native client for Rex terminal servers. Keep its own nixpkgs pin so
    # builds hit the rex-rune Cachix cache (modules/nixos/nix.nix).
    rex-rune.url = "github:shuv1337/rex-rune";
  };

  outputs = inputs @ {
    self,
    nixpkgs,
    home-manager,
    darwin,
    ...
  }: let
    inherit (nixpkgs) lib;
    hosts = import ./config/host.nix;
    systems = lib.unique (map (host: host.system) (builtins.attrValues hosts));
    theme = import ./lib/theme.nix {inherit lib;};
    mkSpecialArgs = host: {inherit inputs host theme;};

    mkHomeManager = host: {
      useGlobalPkgs = true;
      backupFileExtension = "backup";
      useUserPackages = true;
      extraSpecialArgs = mkSpecialArgs host;
      users.${host.username} = import ./home;
    };

    mkDarwinConfiguration = host:
      darwin.lib.darwinSystem {
        inherit (host) system;
        specialArgs = mkSpecialArgs host;
        modules = [
          ./hosts/${host.hostname}
          home-manager.darwinModules.home-manager
          {home-manager = mkHomeManager host;}
        ];
      };

    mkNixosConfiguration = host:
      nixpkgs.lib.nixosSystem {
        inherit (host) system;
        specialArgs = mkSpecialArgs host;
        modules = [
          ./hosts/${host.hostname}
          home-manager.nixosModules.home-manager
          {home-manager = mkHomeManager host;}
        ];
      };
  in {
    darwinConfigurations.Diamond = mkDarwinConfiguration hosts.Diamond;
    nixosConfigurations.Bort = mkNixosConfiguration hosts.Bort;

    packages = lib.genAttrs systems (system: let
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = package:
          builtins.elem (lib.getName package) ["berkeley-mono-nerd-font" "iowan-old-style" "macos-tahoe-cursor" "rex" "sf-pro-text"];
      };
    in
      lib.filterAttrs (_: package: lib.meta.availableOn pkgs.stdenv.hostPlatform package)
      (import ./pkgs {inherit pkgs;}));

    checks = lib.genAttrs systems (system:
      import ./checks {
        pkgs = nixpkgs.legacyPackages.${system};
        nixosUsername = hosts.Bort.username;
        nixosConfig =
          if system == hosts.Bort.system
          then self.nixosConfigurations.Bort.config
          else null;
        darwinConfig =
          if system == hosts.Diamond.system
          then self.darwinConfigurations.Diamond.config
          else null;
      });

    formatter = lib.genAttrs systems (
      system: nixpkgs.legacyPackages.${system}.alejandra
    );
  };
}
