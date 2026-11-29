# Official blender.org build: ships precompiled CUDA/OptiX/HIP kernels, so GPU
# rendering works without building nixpkgs' blender with cudaSupport.
{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  wayland,
  libdecor,
  libx11,
  libxi,
  libxxf86vm,
  libxfixes,
  libxrender,
  libsm,
  libice,
  libxkbcommon,
  libGLU,
  libglvnd,
  numactl,
  SDL2,
  libdrm,
  ocl-icd,
  openal,
  alsa-lib,
  libpulseaudio,
  zlib,
  vulkan-loader,
}: let
  libs = [
    wayland
    libdecor
    libx11
    libxi
    libxxf86vm
    libxfixes
    libxrender
    libsm
    libice
    libxkbcommon
    libGLU
    libglvnd
    numactl
    SDL2
    libdrm
    ocl-icd
    stdenv.cc.cc.lib
    openal
    alsa-lib
    libpulseaudio
    zlib
    vulkan-loader
  ];
in
  stdenv.mkDerivation rec {
    pname = "blender-bin";
    version = "5.3.0";

    src = fetchurl {
      url = "https://download.blender.org/release/Blender${lib.versions.majorMinor version}/blender-${version}-linux-x64.tar.xz";
      hash = "sha256-2suCZBl6P3/aYAEoWlpQb8l+6UOIEmHCw71jyILyLgU=";
    };

    nativeBuildInputs = [makeWrapper];

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    dontPatchELF = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/libexec $out/bin $out/share/applications $out/share/icons/hicolor/scalable/apps
      cp -r . $out/libexec/blender
      mv $out/libexec/blender/blender.desktop $out/share/applications/blender.desktop
      cp $out/libexec/blender/blender.svg $out/share/icons/hicolor/scalable/apps/blender.svg

      interp="$(cat $NIX_CC/nix-support/dynamic-linker)"
      patchelf --set-interpreter "$interp" $out/libexec/blender/blender
      for py in $out/libexec/blender/*/python/bin/python3*; do
        [ -L "$py" ] || patchelf --set-interpreter "$interp" "$py"
      done

      makeWrapper $out/libexec/blender/blender $out/bin/blender \
        --prefix LD_LIBRARY_PATH : /run/opengl-driver/lib:${lib.makeLibraryPath libs}

      runHook postInstall
    '';

    meta = {
      description = "3D creation suite (official upstream binary with CUDA/OptiX)";
      homepage = "https://www.blender.org";
      license = lib.licenses.gpl3Plus;
      platforms = ["x86_64-linux"];
      mainProgram = "blender";
    };
  }
