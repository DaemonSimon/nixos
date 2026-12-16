# modules/nixos/filechooser.nix
# Browser/app file dialogs (upload, save) open yazi in kitty via xdg-desktop-portal-termfilechooser
{ pkgs, ... }:
{
  xdg.portal = {
    extraPortals = [ pkgs.xdg-desktop-portal-termfilechooser ];
    config.common."org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
    config.hyprland."org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
  };
  environment.systemPackages = [ pkgs.xdg-desktop-portal-termfilechooser ];
}
