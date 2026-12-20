{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}: let
  # Stable channel manifest: https://blob.superlogical.com/api/releases/rex/stable
  version = "1.0.1";
  commit = "fd6318a2a8b1aeb29f554dc25d55aaaa8febbdb0";
  artifacts = {
    x86_64-linux = {
      arch = "amd64";
      hash = "sha256-XtvQI+g3uIzDdrVHrAyECAkZMLphy5QeW0KdoeIqGaw=";
    };
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-hmj5qJXEROGMbfgwlOKQzbkgxa58vJLrTT4S/BDQXOo=";
    };
  };
  artifact = artifacts.${stdenv.hostPlatform.system} or (throw "rex: unsupported system ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation {
    pname = "rex";
    inherit version;

    src = fetchurl {
      url = "https://blob.superlogical.com/download/rex/stable/${commit}/rex-linux-${artifact.arch}.tar.gz";
      inherit (artifact) hash;
    };
    sourceRoot = ".";

    nativeBuildInputs = [autoPatchelfHook];
    # Go binary: stripping breaks its embedded build metadata.
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 rex "$out/bin/rex"
      runHook postInstall
    '';

    meta = {
      description = "Rex terminal multiplexer server and CLI by Superlogical";
      homepage = "https://www.superlogical.com/rex";
      license = lib.licenses.unfree;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = builtins.attrNames artifacts;
      mainProgram = "rex";
    };
  }
