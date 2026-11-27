# Prebuilt clice language server, pinned to the nightly that still resolves
# `import <header>;` (later nightlies fail with "clice does not build header
# units"). The binary finds its Clang resource headers at ../lib/clang.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}: let
  version = "1.1.2026112412";
  sources = {
    x86_64-linux = {
      target = "x86_64-unknown-linux-gnu";
      hash = "sha256-f5faPepym06xWgoXCOlBz9CU/vRN6dsdtLf9vKIxeS8=";
    };
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-KoiUULw2w83b7NvQHIsYKK9JYG6dY6i39aKUxItZMRA=";
    };
  };
  source =
    sources.${stdenv.hostPlatform.system}
    or (throw "clice: unsupported system ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation {
    pname = "clice";
    inherit version;

    src = fetchurl {
      url = "https://github.com/clice-io/clice/releases/download/v${version}/clice-${version}.${source.target}.tar.gz";
      inherit (source) hash;
    };

    sourceRoot = "clice";

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [autoPatchelfHook];

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r bin lib "$out/"
      install -Dm644 clice.toml "$out/share/clice/clice.toml"
      runHook postInstall
    '';

    meta = {
      description = "Language server for modern C++ built on Clang";
      homepage = "https://github.com/clice-io/clice";
      license = lib.licenses.asl20;
      platforms = builtins.attrNames sources;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      mainProgram = "clice";
    };
  }
