{
  pkgs,
  ...
}:

{
  # COSMIC https://wiki.nixos.org/wiki/COSMIC

  # Enable the COSMIC login manager
  services.displayManager.cosmic-greeter.enable = true;

  # Enable the COSMIC desktop environment
  services.desktopManager.cosmic.enable = true;
}
