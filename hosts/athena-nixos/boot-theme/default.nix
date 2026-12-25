# Boot appearance for athena-nixos (UTM / QEMU aarch64 guest).
# Replace background.png with your own image. PNG or JPEG content both work.
{ pkgs, ... }:
let
  resolution = "1920x1080";

  # Plain RGB PNG for GRUB and Plymouth, capped in size to save space in /boot.
  background = pkgs.runCommand "boot-background.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick ${./background.png} -resize '2560x1600>' -strip -depth 8 -type TrueColor PNG24:$out
  '';

  grubTheme = pkgs.runCommand "grub-theme-athena" { nativeBuildInputs = [ pkgs.buildPackages.grub2 ]; } ''
    mkdir -p $out
    cp ${./theme.txt} $out/theme.txt
    cp ${background} $out/background.png
    for size in 20 24; do
      grub-mkfont -s $size -o $out/dejavu-$size.pf2 \
        ${pkgs.dejavu_fonts.minimal}/share/fonts/truetype/DejaVuSans.ttf
    done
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
    splashImage = background;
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
