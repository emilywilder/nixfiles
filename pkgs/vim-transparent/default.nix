{
  lib,
  vimUtils,
  fetchFromGitHub,
}:

vimUtils.buildVimPlugin {
  pname = "vim-transparent";
  version = "0-unstable-2024-06-22";

  src = fetchFromGitHub {
    owner = "emilywilder";
    repo = "vim-transparent";
    rev = "7b34267878b985677e2a1209004439972dbcbf8d";
    hash = "sha256-zEH5A9CKaoN5DXJjmC0+j74kBZsfJm+Ztk1qFHeIzts=";
  };

  meta = {
    description = "Make vim color schemes use a transparent background";
    homepage = "https://github.com/emilywilder/vim-transparent";
    platforms = lib.platforms.all;
  };
}
