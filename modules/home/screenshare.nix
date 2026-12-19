# modules/home/screenshare.nix
# Screen sharing via xdg-desktop-portal-hyprland without the second picker.
#
# Vesktop (and every other app) first shows its own dialog, then the portal opens
# hyprland-share-picker and you have to pick the screen a second time. Here the
# portal gets our own picker, which answers instantly with the main monitor.
#
# Need the normal picker once (e.g. to share a single window)?
#   touch $XDG_RUNTIME_DIR/share-picker-manual   # manual picker on
#   rm    $XDG_RUNTIME_DIR/share-picker-manual   # back to auto
{ pkgs, ... }:

let
  mainMonitor = "DP-2"; # 2560x1440 in the middle, see dotfiles/hypr/settings/monitors.lua

  sharePicker = pkgs.writeShellScript "auto-share-picker" ''
    if [ -e "''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/share-picker-manual" ]; then
      exec ${pkgs.xdg-desktop-portal-hyprland}/bin/hyprland-share-picker "$@"
    fi

    # xdph selection format: [SELECTION]<flags>/<type>:<value> (flag r = allow restore token)
    echo "[SELECTION]r/screen:${mainMonitor}"
  '';
in
{
  xdg.configFile."hypr/xdph.conf".text = ''
    screencopy {
        custom_picker_binary = ${sharePicker}
    }
  '';
}
