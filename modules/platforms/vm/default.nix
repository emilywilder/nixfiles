{
  inputs,
  lib,
  config,
  ...
}:
{
  imports = [
    (inputs.self + /modules/platforms/virtualized)
  ];

  boot.loader.grub = {
    enable = true;
    devices = [ "nodev" ];
    efiSupport = true;
    gfxmodeEfi = "1024x768";
    default = 2;
    configurationLimit = 10;
  };

  #boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Show IP addresses on tty
  services.getty.helpLine = "\nenp0s1:\n\tIPv4:\t\\4{enp0s1}\n\tIPv6:\t\\6{enp0s1}";

  
  services.displayManager.autoLogin = lib.mkIf config.services.displayManager.cosmic-greeter.enable {
      enable = true;
      user = config.my.username;
  };
}
