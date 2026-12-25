# Boot appearance for athena-nixos (UTM / QEMU aarch64 guest).
# background.png is the GRUB background. Replace it with any PNG or JPEG image.
{ lib, pkgs, ... }:
let
  resolution = "2560x1440";

  size = lib.splitString "x" resolution;

  # WhiteSur's icons, fonts and layout. The repo's own NixOS module only
  # supports x86_64, so the theme is assembled here instead.
  grub2-themes = pkgs.fetchFromGitHub {
    owner = "vinceliuice";
    repo = "grub2-themes";
    rev = "4c5a77125b93f833edc9bf7b14a899faa8ac79c6";
    hash = "sha256-H4IIqM+fmq9t3ZPHGs9kiuoQzau9AhCGQBSfClqQ/44=";
  };

  grubTheme = pkgs.runCommand "grub-theme-whitesur-custom" {
    nativeBuildInputs = [ pkgs.imagemagick ];
    src = grub2-themes;
    image = ./background.png;
    width = lib.head size;
    height = lib.last size;
  } "bash ${./build-grub-theme.sh}";
in
{
  boot.loader.grub = {
    gfxmodeEfi = "${resolution},auto";
    gfxpayloadEfi = "keep";
    splashImage = "${grubTheme}/background.jpg";
    theme = grubTheme;
  };

  boot.plymouth = {
    enable = true;
    theme = "motion";
    # Only this theme. The full collection is about 524 MB.
    themePackages = [
      (pkgs.adi1090x-plymouth-themes.override { selected_themes = [ "motion" ]; })
    ];
  };

  boot.kernelParams = [
    # The last console= gets the boot messages. Without these, the ARM firmware
    # tables send everything to the serial port.
    "console=ttyAMA0"
    "console=tty0"
    # Otherwise Plymouth sees the serial console and falls back to text.
    "plymouth.ignore-serial-consoles"
    # The modern replacement for vga=795.
    "video=Virtual-1:${resolution}"
  ];
}
