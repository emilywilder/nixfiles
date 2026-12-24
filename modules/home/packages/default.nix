{
  pkgs,
  ...
}:

{
  home.packages = [
    # utilities
    pkgs.coreutils
    pkgs.util-linux
    pkgs.file
    pkgs.source-highlight
    pkgs.bat
    pkgs.tree
    pkgs.pdfgrep
    pkgs.xz
    pkgs._7zz
    pkgs.jq
    pkgs.shfmt
    pkgs.shellcheck
    pkgs.ripgrep
    pkgs.eza
    pkgs.stow
    pkgs.wipe
    pkgs.fzf
    pkgs.atuin
    pkgs.glow # cli markdown viewer
    pkgs.imagemagick # cli image processing
    pkgs.nix-direnv
    pkgs.github-cli # gh
    pkgs.github-copilot-cli
    pkgs.shellspec

    # editors
    pkgs.vim
    pkgs.neovim

    # vim/nvim plugins, exposed at /etc/profiles/per-user/$USER/share/vim-plugins/<name>
    (pkgs.linkFarm "vim-plugins" {
      "share/vim-plugins/vim-transparent" = pkgs.vimPlugins.vim-transparent;
      "share/vim-plugins/xoria256" = pkgs.vimPlugins.xoria256;
    })
    pkgs.vimPlugins.transparent-nvim

    # terminal emulators and multiplexers
    pkgs.tmux

    # shells
    pkgs.powershell

    # shell plugins
    pkgs.zsh-fzf-tab
    pkgs.zsh-functional

    # scm
    pkgs.git
    pkgs.git-filter-repo

    # languages
    pkgs.python3
    pkgs.perl
    pkgs.nodejs
    pkgs.R

    # haskell
    (pkgs.ghc.withPackages (
      hsPkgs: with hsPkgs; [
        turtle # Faster startup time with all external shell commands
        shh # Piping operators and other goodies
        shh-extras # Try shh as an interactive shell
        cabal-install
        stack
        haskell-language-server
      ]
    ))

    # build tools
    pkgs.just

    # own tools
    pkgs.scripts # git-stash-backup, git-email-migrate, git-find-by-remote
    pkgs.git-forkmap
    pkgs.dsc-depgraph

    # networking utilities
    pkgs.wget
    pkgs.socat
    pkgs.openssh
    pkgs.nmap
    pkgs.dnsutils # Network diagnostics (e.g., dig)
  ];
}
