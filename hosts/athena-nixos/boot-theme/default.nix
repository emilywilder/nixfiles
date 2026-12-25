# Boot appearance for athena-nixos (UTM / QEMU aarch64 guest).
# Replace background.png with your own image. PNG or JPEG content both work.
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

  # Image for the init screen, capped in size to save space in /boot.
  background = pkgs.runCommand "boot-background.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick ${./background.png} -resize '2560x1600>' -strip -depth 8 -type TrueColor PNG24:$out
  '';

  plymouthTheme = pkgs.runCommand "plymouth-theme-boot-status" { } ''
    dir=$out/share/plymouth/themes/boot-status
    mkdir -p $dir
    cp ${./boot-status.script} $dir/boot-status.script
    cp ${background} $dir/background.png
    printf '%s\n' \
      '[Plymouth Theme]' \
      'Name=boot-status' \
      'Description=Background image with systemd unit names' \
      'ModuleName=script' \
      "" \
      '[script]' \
      "ImageDir=$dir" \
      "ScriptFile=$dir/boot-status.script" > $dir/boot-status.plymouth
  '';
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
    theme = "boot-status";
    themePackages = [ plymouthTheme ];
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
