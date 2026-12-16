# modules/home/filechooser.nix
# Config for xdg-desktop-portal-termfilechooser: use yazi inside kitty as file picker
{ pkgs, ... }:
{
  xdg.configFile."xdg-desktop-portal-termfilechooser/config".text = ''
    [filechooser]
    cmd=${pkgs.xdg-desktop-portal-termfilechooser}/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh
    default_dir=$HOME
    env=TERMCMD=${pkgs.kitty}/bin/kitty --class file_chooser
    open_mode=suggested
    save_mode=last
  '';
}
