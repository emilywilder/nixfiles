{
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    (inputs.self + /modules/home)
  ];

  home.packages = [
    # utilities
    pkgs.kitty
    pkgs.pciutils
    pkgs.graphviz
    pkgs.entr # run program on file change
    pkgs.exiftool # edit metadata
    pkgs.fdupes # handle duplicate files
    pkgs.claude-code # use claude in CLI
    pkgs.oh-my-posh

    # notes
    pkgs.obsidian

    # networking utilities
    pkgs.net-tools

    # databases
    pkgs.sqlite
    pkgs.postgresql

    # graphically enabled cli tools
    pkgs.fastfetch # generate system info
    pkgs.tdf # view pdfs
    pkgs.yazi # split file manager
    pkgs.presenterm # view markdown

    # development tools
    pkgs.intellij-idea
    pkgs.pycharm
    pkgs.vscode

    # internet
    pkgs.brave # browser
    pkgs.brave-search-cli # cli search tool
    pkgs.kdePackages.kdeconnect-kde # cross host copy/paste

    # latex
    pkgs.tectonic
    pkgs.lyx
  ];

  # autostart 1password at login
  xdg.configFile."autostart/1password.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=1Password
    Exec=1password --silent
    X-GNOME-Autostart-enabled=true
  '';

  home.stateVersion = "25.05";

}
