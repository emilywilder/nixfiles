{
  lib,
  vimUtils,
  fetchFromGitHub,
}:

vimUtils.buildVimPlugin {
  pname = "xoria256";
  version = "0-unstable-2021-03-02";

  src = fetchFromGitHub {
    owner = "emilywilder";
    repo = "xoria256";
    rev = "8cd1ebf5bd35e452df1eb029fbdc4f2031f930e5";
    hash = "sha256-tKhGFhiar0Qh951EGdfaE85Q9+AWrv1Q3URxK4zzy6g=";
  };

  meta = {
    description = "Dark 256-color vim color scheme";
    homepage = "https://github.com/emilywilder/xoria256";
    platforms = lib.platforms.all;
  };
}
