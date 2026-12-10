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

  home.stateVersion = "24.11";

  home.packages = [
    # utilities
    pkgs.graphviz
    pkgs._1password-cli

    # ai
    pkgs.ollama # local LLM inference
    pkgs.claude-code # use claude in CLI
    pkgs.claude-code-acp # agentic claude integration

    # editors
    pkgs.vscode

    # terminal emulators and multiplexers
    pkgs.kitty

    # build tools
    pkgs.uv

    # networking utilities
    pkgs.iproute2mac

    # databases
    pkgs.sqlite
    pkgs.postgresql

    # emulators / virtualization
    pkgs.qemu
    pkgs.utm
    pkgs.podman
    pkgs.podman-compose
    pkgs.podman-desktop

    # graphically enabled cli tools
    pkgs.fastfetch # generate system info
    pkgs.tdf # view pdfs
    pkgs.yazi # split file manager
    pkgs.presenterm # view markdown

    # GUI programs
    pkgs.obsidian
    pkgs.halloy # irc
  ];
}
