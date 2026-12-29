{
  config,
  pkgs,
  inputs,
  ...
}:
# Common to both nixos and nix-darwin.
{
  imports = [
    (inputs.self + /modules/options)
    (inputs.self + /modules/config-revision)
  ];

  nixpkgs.overlays = [
    inputs.self.overlays.stable-packages
    inputs.self.overlays.pins
    inputs.self.overlays.packages
    # pkgs.scripts
    inputs.scripts.overlays.default
  ];

  nixpkgs.config.allowUnfree = true;

  users.users.${config.my.username} = {
    openssh.authorizedKeys.keys = config.my.openssh.keys;
  };

  time.timeZone = "America/New_York";

  nix = {
    package = pkgs.lix;
    settings.experimental-features = [ "nix-command flakes" ];
    channel.enable = false;
    registry = {
      nixpkgs.flake = inputs.nixpkgs;
      nixpkgs-nixos.flake = inputs.nixpkgs-nixos;
      nixpkgs-nixos-unstable.flake = inputs.nixpkgs-nixos-unstable;
      nixpkgs-darwin.flake = inputs.nixpkgs-darwin;
    };
  };

  programs.zsh.enable = true;
  # .zshrc runs compinit itself, with its dump in $XDG_CACHE_HOME; a second run
  # in /etc/zshrc only slows startup and leaves a .zcompdump in $ZDOTDIR
  programs.zsh.enableGlobalCompInit = false;

  # expose plugin data in /etc/profiles/per-user/<user>/share
  environment.pathsToLink = [
    "/share/vim-plugins"
    "/share/zsh-functional"
    "/share/fzf-tab"
  ];

  environment.systemPackages = with pkgs; [
    vim
    wget
    zsh
    git
    just
    stow
  ];

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
  ];
}
