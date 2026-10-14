{
  config,
  lib,
  pkgs,
  inputs,
  my,
  ...
}:

{
  imports = [
    (inputs.self + /modules/home)
  ];

  home.stateVersion = "25.05";

  home.packages = [
    # utilities
    pkgs.pciutils
    pkgs.graphviz
    pkgs._1password-cli
    pkgs.entr # run program on file change
    pkgs.exiftool # edit metadata
    pkgs.fdupes # handle duplicate files
    pkgs.ollama # local LLM inference
    pkgs.claude-code # use claude in CLI

    # networking utilities
    pkgs.net-tools

    # databases
    pkgs.sqlite
    pkgs.postgresql

    # virtualization
    pkgs.qemu
    pkgs.podman
    pkgs.podman-compose

    # graphically enabled cli tools
    pkgs.fastfetch # generate system info
    pkgs.tdf # view pdfs
    pkgs.yazi # split file manager
    pkgs.presenterm # view markdown

    # GUI apps
    pkgs.jetbrains.idea
    pkgs.jetbrains.pycharm
    pkgs.firefox

    # latex
    pkgs.texliveFull
    pkgs.lyx
  ];
}
