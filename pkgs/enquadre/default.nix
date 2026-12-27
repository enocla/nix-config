{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  undmg,
  libgcc,
  libnotify,
  libpulseaudio,
  libxcb,
  libxkbcommon,
  tesseract,
  vulkan-loader,
  wayland,
  xdg-utils,
}: let
  inherit (stdenv.hostPlatform) isDarwin system;
  releases = {
    x86_64-linux = {
      asset = "linux-amd64.tar.xz";
      hash = "sha256-nw8t+jboNBgneD6bvDkPhyXi1HXlgtYZ5cbuA0fLZfQ=";
    };
    aarch64-linux = {
      asset = "linux-arm64.tar.xz";
      hash = "sha256-ykN7dzMLEtF7tSko3EwwcKdgO86CrVjU+nqMBntZlS4=";
    };
    aarch64-darwin = {
      asset = "macos-arm64.dmg";
      hash = "sha256-WKDrBlTpKpK5F8XMz8/sgCQdNvYqiI94ssjq2U0vEP8=";
    };
    x86_64-darwin = {
      asset = "macos-x64.dmg";
      hash = "sha256-sxf2CGc/33zerEP2xlHkIr+wNaGgJpnVakXakHJmf28=";
    };
  };
  release = releases.${system};
  tesseractEnglish = tesseract.override {enableLanguages = ["eng"];};
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "enquadre";
    version = "0.1.22";

    src = fetchurl {
      url = "https://github.com/Microck/enquadre/releases/download/v${finalAttrs.version}/enquadre-${finalAttrs.version}-${release.asset}";
      inherit (release) hash;
    };

    nativeBuildInputs =
      if isDarwin
      then [undmg]
      else [autoPatchelfHook makeWrapper];
    buildInputs = lib.optionals (!isDarwin) [libgcc libxcb libxkbcommon];
    runtimeDependencies = lib.optionals (!isDarwin) [libpulseaudio vulkan-loader wayland];

    sourceRoot = lib.optionalString isDarwin ".";
    dontConfigure = true;
    dontBuild = true;
    # Preserve the signature on the upstream macOS app.
    dontFixup = isDarwin;
    dontStrip = true;

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/bin"
      ${
        if isDarwin
        then ''
          mkdir -p "$out/Applications"
          cp -R Enquadre.app "$out/Applications/"
          ln -s ../Applications/Enquadre.app/Contents/MacOS/Enquadre "$out/bin/Enquadre"
        ''
        else ''
          install -m755 Enquadre "$out/bin/Enquadre"
          cp -r share "$out/"
          install -Dm644 LICENSE "$out/share/licenses/enquadre/LICENSE"
          wrapProgram "$out/bin/Enquadre" \
            --prefix PATH : ${lib.makeBinPath [libnotify tesseractEnglish xdg-utils]}
        ''
      }

      runHook postInstall
    '';

    meta = {
      description = "Screenshot capture and annotation tool";
      homepage = "https://github.com/Microck/enquadre";
      license = lib.licenses.agpl3Only;
      mainProgram = "Enquadre";
      platforms = builtins.attrNames releases;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  })
