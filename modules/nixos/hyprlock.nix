# modules/nixos/hyprlock.nix
#
# Lock screen, HOUSE side: the PAM service that lets the normal user password
# unlock hyprlock. Locking only covers the screen; the session and every open
# app keep running. Package, look and SUPER+L are on the home side
# (modules/home/hyprlock.nix, dotfiles/hypr/settings/keybinds.lua).
#
# Not `programs.hyprlock.enable`: that also switches on hypridle (automatic
# lock when idle), and only locking by hand is wanted.
{ ... }:
{
  security.pam.services.hyprlock = { };
}
