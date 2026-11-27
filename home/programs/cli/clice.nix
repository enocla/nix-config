{
  config,
  lib,
  pkgs,
  ...
}: let
  clice = pkgs.callPackage ../../../pkgs/clice {};
  libcxx = pkgs.llvmPackages.libcxx.dev;
  x11Headers = pkgs.symlinkJoin {
    name = "x11-headers";
    paths = [pkgs.libx11.dev pkgs.xorgproto];
  };
in {
  home.packages = [clice];

  # Linux only: clice reads libc++ (matching the system clang) and the X11
  # headers from these stable paths, used by both Neovim and VS Code. Managing
  # them here keeps the store paths alive across garbage collection. macOS uses
  # the SDK's libc++, and Neovim writes its own cassert module map there.
  home.file = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    ".local/share/clice/libcxx-headers".source = libcxx;
    ".local/share/clice/x11-headers".source = x11Headers;
    # Clang header-module compatibility for GCC-style `import <cassert>;`. The
    # glibc path follows the system clang's, so the two never drift apart.
    ".local/share/clice/cpp20/cassert.modulemap".text = ''
      // Clang header-module compatibility for GCC-style import <cassert>.
      module clice_cassert [system] {
        header "${config.home.homeDirectory}/.local/share/clice/libcxx-headers/include/c++/v1/cassert"
        header "${pkgs.clang.libc_dev}/include/assert.h"
        export *
      }
    '';
  };
}
