{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "zsh-functional";
  version = "0-unstable-2015-02-23";

  src = fetchFromGitHub {
    owner = "emilywilder";
    repo = "zsh-functional";
    rev = "cb44a61cd38599f794a09f44c0a46cddbb725b2a";
    hash = "sha256-Vc/E/ERenr9BkhM/P28ZjTfAsg3ayJ7accVrNFR1jnc=";
  };

  dontConfigure = true;
  dontBuild = true;

  # functional.plugin.zsh loads functions from `$0:h/src`, so keep that layout.
  installPhase = ''
    runHook preInstall
    install -Dm644 functional.plugin.zsh -t $out/share/zsh-functional
    cp -r src $out/share/zsh-functional/src
    runHook postInstall
  '';

  meta = {
    description = "Higher order functions (map, filter, fold, ...) for zsh";
    homepage = "https://github.com/emilywilder/zsh-functional";
    platforms = lib.platforms.all;
  };
}
