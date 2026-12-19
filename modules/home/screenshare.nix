# modules/home/screenshare.nix
# Screen sharing on Hyprland: one dialog, chosen inside Vesktop, no delay.
#
# Two parts:
#
# 1. Portal picker. Vesktop (and every other app) first shows its own dialog,
#    then the portal opens hyprland-share-picker and you pick a second time.
#    Our picker answers instantly instead:
#      - Vesktop wrote what you chose in Stream Settings to
#        $XDG_RUNTIME_DIR/vesktop-share-target -> share exactly that
#      - anything else (browser, OBS, plugin off) -> the main monitor
#
# 2. Vencord plugin "HyprlandScreenShare" (dotfiles/vesktop/hyprland-screenshare).
#    Adds a "Source" section to Vesktop's Stream Settings (every screen and
#    window via hyprctl, preview via grim) and opens the dialog without the
#    ~1 s portal delay. It shows up in Vencord's plugin list and can be
#    switched off there. Vesktop itself is not modified: the plugin is appended
#    to the Vencord files in ~/.config/vesktop/vencord-custom, the same way
#    vesktop.nix keeps the mute/deafen bridge alive. Vencord's updater rewrites
#    those files, so a path unit re-appends the plugin whenever that happens;
#    each block carries a version mark, so a changed plugin replaces the old one.
#
# Need the normal picker once (e.g. to share a single window from the browser)?
#   touch $XDG_RUNTIME_DIR/share-picker-manual   # manual picker on
#   rm    $XDG_RUNTIME_DIR/share-picker-manual   # back to auto
{ config, osConfig, pkgs, lib, ... }:

let
  mainMonitor = "DP-2"; # 2560x1440 in the middle, see dotfiles/hypr/settings/monitors.lua

  # ---- 1. portal picker -------------------------------------------------------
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

  # ---- 2. Vencord plugin --------------------------------------------------------
  pluginDir = ./dotfiles/vesktop/hyprland-screenshare;
  pluginNative = pkgs.replaceVars "${pluginDir}/native.js" {
    hyprctl = "${osConfig.programs.hyprland.package}/bin/hyprctl"; # same Hyprland as the running session
    grim = "${pkgs.grim}/bin/grim";
  };
  pluginRenderer = "${pluginDir}/plugin.js";

  customDir = "${config.home.homeDirectory}/.config/vesktop/vencord-custom";
  mainFile = "${customDir}/vencordDesktopMain.js";
  rendererFile = "${customDir}/vencordDesktopRenderer.js";

  flock = "${pkgs.util-linux}/bin/flock";
  awk = "${pkgs.gawk}/bin/awk";

  # Idempotent: (re)appends the plugin between begin/end marks, never touches Vencord itself.
  ensurePlugin = pkgs.writeShellScript "vesktop-hyprland-share-guard" ''
    set -eu
    custom=${lib.escapeShellArg customDir}
    [ -d "$custom" ] || exit 0

    # same lock as the mute/deafen bridge in vesktop.nix, so both never write at once
    exec 9>"$custom/.bridge.lock"
    ${flock} 9

    # $1 = target file, $2 = block to append
    apply() {
      file=$1
      src=$2
      [ -f "$file" ] || return 0
      version=$(basename "$(dirname "$src")")-$(basename "$src")
      begin="/* [hypr-share-begin $version] */"

      # current version already there -> nothing to do
      grep -qF "$begin" "$file" && return 0

      chmod u+w "$file"
      # drop an older version of the block, if any
      if grep -qF '/* [hypr-share-begin ' "$file"; then
        ${awk} '
          index($0, "/* [hypr-share-begin ") == 1 { skip = 1; next }
          index($0, "/* [hypr-share-end] */") == 1 { skip = 0; next }
          !skip
        ' "$file" > "$file.hypr-share.tmp"
        mv "$file.hypr-share.tmp" "$file"
      fi
      {
        printf '\n%s\n' "$begin"
        cat "$src"
        printf '\n%s\n' "/* [hypr-share-end] */"
      } >> "$file"
      echo "vesktop-hyprland-share: plugin applied to $file"
    }

    apply ${lib.escapeShellArg mainFile} ${pluginNative}
    apply ${lib.escapeShellArg rendererFile} ${pluginRenderer}

    # Vencord's plugin info dialog reads PluginMeta[name] (built-in table, one entry per
    # plugin) and crashes for a plugin missing there. Add one entry, the way Vencord lists
    # its own user plugins. If the table cannot be found after an update, plugin.js stays
    # out of the plugin list instead of crashing it (window.__hyprShareMeta is not set).
    renderer=${lib.escapeShellArg rendererFile}
    meta='"HyprlandScreenShare":(window.__hyprShareMeta=!0,'
    if [ -f "$renderer" ] && ! grep -qF "$meta" "$renderer"; then
      ${pkgs.gnused}/bin/sed -E -i \
        '0,/([A-Za-z_$][A-Za-z0-9_$]*=\{)(\[[A-Za-z_$][A-Za-z0-9_$]*\.name\]:\{folderName:")/s//\1"HyprlandScreenShare":(window.__hyprShareMeta=!0,{folderName:"hyprlandScreenShare",userPlugin:!0}),\2/' \
        "$renderer"
      if grep -qF "$meta" "$renderer"; then
        echo "vesktop-hyprland-share: plugin meta added"
      else
        echo "vesktop-hyprland-share: PluginMeta not found, plugin runs without a plugin list entry" >&2
      fi
    fi
  '';
in
{
  xdg.configFile."hypr/xdph.conf".text = ''
    screencopy {
        custom_picker_binary = ${sharePicker}
    }
  '';

  # Apply the plugin at login and again whenever Vencord's updater rewrites its files.
  systemd.user.services.vesktop-hyprland-share = {
    Unit = {
      Description = "Apply the HyprlandScreenShare Vencord plugin to Vesktop";
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${ensurePlugin}";
    };
    Install = {
      WantedBy = [ "default.target" ];
    };
  };

  systemd.user.paths.vesktop-hyprland-share-watch = {
    Unit = {
      Description = "Watch Vesktop's Vencord files for updates";
    };
    Path = {
      Unit = "vesktop-hyprland-share.service";
      PathModified = [ mainFile rendererFile ];
    };
    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
