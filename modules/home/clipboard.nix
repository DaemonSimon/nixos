# modules/home/clipboard.nix
# Clipboard that survives closing the app you copied from, plus a short
# "copied" popup.
#
# Fixes: on Wayland the clipboard content lives in the app you copied from.
# Close the YouTube tab or Discord and the content is gone, paste does
# nothing. wl-clip-persist grabs a copy of every new selection and keeps
# offering it after the source app is closed.
#
# The popup: a `wl-paste --watch` user service runs a small script on every
# clipboard change and sends a ~1 s notification (shown by quickshell).
# wl-clip-persist re-offers the same content, which counts as a new
# selection, so the script remembers a hash of the last content and stays
# quiet on repeats. Password managers mark their copies as "sensitive";
# those get no popup and no preview.
#
# History: cliphist stores every copy (text and images, last 750) in
# ~/.cache/cliphist/db, so it also survives a reboot. SUPER+SHIFT+V
# (dotfiles/hypr/settings/keybinds.lua) runs `clipboard-history`: a fuzzel
# list to search and pick an old entry, which goes back into the clipboard,
# ready for Ctrl+V. fuzzel is only used as that picker. Sensitive copies are
# not stored. Wipe the history: `cliphist wipe`.
{ pkgs, ... }:
let
  # How long the "copied" popup stays, in milliseconds.
  popupMs = "1200";

  history = pkgs.writeShellScriptBin "clipboard-history" ''
    ${pkgs.cliphist}/bin/cliphist list \
      | ${pkgs.fuzzel}/bin/fuzzel --dmenu --prompt "Zwischenablage: " --width 60 \
      | ${pkgs.cliphist}/bin/cliphist decode \
      | ${pkgs.wl-clipboard}/bin/wl-copy
  '';

  notifyOnCopy = pkgs.writeShellScript "clipboard-notify" ''
    # wl-paste --watch sets CLIPBOARD_STATE: data | nil | clear | sensitive
    [ "''${CLIPBOARD_STATE:-data}" = "data" ] || exit 0

    state="''${XDG_RUNTIME_DIR:-/tmp}/clipboard-notify"
    tmp="$(${pkgs.coreutils}/bin/mktemp)"
    trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
    ${pkgs.coreutils}/bin/cat > "$tmp"

    hash="$(${pkgs.coreutils}/bin/sha256sum "$tmp" | ${pkgs.coreutils}/bin/cut -d' ' -f1)"
    [ "$hash" = "$(${pkgs.coreutils}/bin/cat "$state.hash" 2>/dev/null)" ] && exit 0
    echo "$hash" > "$state.hash"

    if ${pkgs.wl-clipboard}/bin/wl-paste --list-types | ${pkgs.gnugrep}/bin/grep -q '^text/'; then
      # First 80 characters, line breaks flattened, as a preview.
      body="$(${pkgs.coreutils}/bin/head -c 300 "$tmp" | ${pkgs.coreutils}/bin/tr '\n\t' '  ' | ${pkgs.coreutils}/bin/cut -c1-80)"
    else
      body="Bild / Datei"
    fi

    # Reuse the last popup's id, so fast copying replaces it instead of stacking.
    id="$(${pkgs.coreutils}/bin/cat "$state.id" 2>/dev/null)"
    ${pkgs.libnotify}/bin/notify-send -a Zwischenablage -t ${popupMs} \
      -h boolean:transient:true -p ''${id:+-r "$id"} \
      "Kopiert" "$body" > "$state.id.new" \
      && ${pkgs.coreutils}/bin/mv "$state.id.new" "$state.id"
  '';
in
{
  home.packages = [ history ];

  services.cliphist = {
    enable = true;
    allowImages = true;
  };

  services.wl-clip-persist = {
    enable = true;
    clipboardType = "regular"; # Ctrl+C clipboard only, not the middle-click selection
  };

  systemd.user.services.clipboard-notify = {
    Unit = {
      Description = "Short notification when something is copied";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --watch ${notifyOnCopy}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
