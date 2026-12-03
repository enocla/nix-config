{
  inputs,
  pkgs,
  ...
}: {
  imports = [inputs.luciole.nixosModules.default];

  programs = {
    # Native Wayland file manager; replaces Nautilus.
    luciole.enable = true;

    appimage = {
      enable = true;
      binfmt = true;
    };

    steam.enable = true;

    fish.enable = true;
    niri = {
      enable = true;
      # Alt-Tab lays previews out in a wrapping grid instead of one scrolling strip.
      package = pkgs.niri.overrideAttrs (old: {
        patches =
          (old.patches or [])
          ++ [
            ../../pkgs/niri/mru-grid.patch
            # Cmd+W / Cmd+Q in the switcher close the selected window / its app.
            ../../pkgs/niri/mru-close-quit.patch
          ];
        # Upstream's MRU tests assume the horizontal strip layout.
        doCheck = false;
      });
    };
    # Backend for Noctalia's screen_recorder plugin. The setcap gsr-kms-server
    # wrapper lets region/monitor capture start without a polkit prompt.
    gpu-screen-recorder = {
      enable = true;
    };
    nix-ld = {
      enable = true;
      libraries = with pkgs; [
        stdenv.cc.cc
        zlib
      ];
    };
    gnupg.agent = {
      enable = true;
      pinentryPackage = pkgs.pinentry-qt;
    };
  };
}
