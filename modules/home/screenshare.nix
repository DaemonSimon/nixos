# modules/home/screenshare.nix
# Screen sharing via xdg-desktop-portal-hyprland without the second picker.
#
# Vesktop (and every other app) first shows its own dialog, then the portal opens
# hyprland-share-picker and you have to pick the screen a second time. Here the
# portal gets our own picker, which answers instantly:
#   1. Vesktop (patched, see modules/nixos/screenshare.nix) wrote what you chose
#      in its Stream Settings to $XDG_RUNTIME_DIR/vesktop-share-target -> share that.
#   2. Anything else (browser, OBS, unpatched Vesktop) -> the main monitor.
#
# Need the normal picker once (e.g. to share a single window from the browser)?
#   touch $XDG_RUNTIME_DIR/share-picker-manual   # manual picker on
#   rm    $XDG_RUNTIME_DIR/share-picker-manual   # back to auto
{ pkgs, ... }:

let
  mainMonitor = "DP-2"; # 2560x1440 in the middle, see dotfiles/hypr/settings/monitors.lua

  sharePicker = pkgs.writeShellScript "auto-share-picker" ''
    runtime="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    manualPicker() { exec ${pkgs.xdg-desktop-portal-hyprland}/bin/hyprland-share-picker "$@"; }

    if [ -e "$runtime/share-picker-manual" ]; then
      manualPicker "$@"
    fi

    # xdph selection format: [SELECTION]<flags>/<type>:<value> (flag r = allow restore token)
    target_file="$runtime/vesktop-share-target"
    if [ -f "$target_file" ] && [ $(( $(date +%s) - $(stat -c %Y "$target_file") )) -lt 30 ]; then
      target=$(cat "$target_file")
      rm -f "$target_file"
      case "$target" in
        screen:*)
          echo "[SELECTION]r/$target"
          exit 0
          ;;
        window-address:0x*)
          # XDPH_WINDOW_SHARING_LIST: <handle>[HC>]<class>[HT>]<title>[HE>]<address, decimal>[HA>]...
          address=$(( 16#''${target#window-address:0x} ))
          handle=$(printf '%s' "$XDPH_WINDOW_SHARING_LIST" | ${pkgs.gawk}/bin/awk \
            -v RS='\\[HA>\\]' -F'\\[HC>\\]|\\[HT>\\]|\\[HE>\\]' -v a="$address" '$4 == a { print $1; exit }')
          if [ -n "$handle" ]; then
            echo "[SELECTION]r/window:$handle"
            exit 0
          fi
          # window vanished or unknown: let the user pick instead of sharing the wrong thing
          manualPicker "$@"
          ;;
      esac
    fi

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
