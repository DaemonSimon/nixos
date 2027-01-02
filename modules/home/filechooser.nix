# modules/home/filechooser.nix
# Config for xdg-desktop-portal-termfilechooser: use yazi inside kitty as file picker
# confirm_os_window_close=0: closing the picker must not ask "Close OS window?"
# (kitty asks because yazi counts as a running program).
{ pkgs, ... }:
{
  xdg.configFile."xdg-desktop-portal-termfilechooser/config".text = ''
    [filechooser]
    cmd=${pkgs.xdg-desktop-portal-termfilechooser}/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh
    default_dir=$HOME
    env=TERMCMD=${pkgs.kitty}/bin/kitty --class file_chooser -o confirm_os_window_close=0
    open_mode=suggested
    save_mode=last
  '';
}
