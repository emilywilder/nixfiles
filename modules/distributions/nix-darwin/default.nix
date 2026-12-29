{
  config,
  inputs,
  ...
}:
{
  imports = [
    ../common
    inputs.home-manager.darwinModules.home-manager
    (inputs.self + /modules/home-manager)
  ];

  # nix-darwin now needs to utilize a primary user as part of the
  # transition from gloabl to user config
  system.primaryUser = config.my.username;

  users = {
    users.${config.my.username} = {
      home = "/Users/${config.my.username}";
    };
  };

  # .zshrc runs compinit itself, with its dump in $XDG_CACHE_HOME; a second run
  # in /etc/zshrc only slows startup and leaves a .zcompdump in $ZDOTDIR
  programs.zsh.enableGlobalCompInit = false;

  nix.gc = {
    automatic = true;
    options = "--delete-older-than 30d";
  };
}
