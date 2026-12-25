# modules/home/kdeconnect.nix
#
# KDE Connect, YOUR ROOM side - starts the daemon (kdeconnectd) and the tray
# icon as systemd user services tied to graphical-session.target, which uwsm
# brings up together with Hyprland. The icon shows up in the quickshell tray.
# Firewall ports are opened in modules/nixos/kdeconnect.nix.
#
# Phone: KDE Connect from F-Droid, grant "All files access" (otherwise the
# PC cannot see Android/media, where WhatsApp keeps its pictures), pair once.
#
#   kdeconnect-app   - window: pair, browse the phone's files, send files
#   kdeconnect-cli   - same from the terminal (kdeconnect-cli --list-devices)
#
# "Browse" mounts the phone via sshfs under /run/user/1000/<device-id>/.
# Files shared from the phone ("Share" -> KDE Connect) land in ~/Downloads.
#
# Remote commands: on the phone, KDE Connect -> "Run command" lists the
# commands below (lock, shut down in 60 s / cancel, mute, screenshot to the
# phone - also while locked: then made from the windows behind the lock -, ...). They run `pc-remote <name>`. The list is written into every
# paired device's runcommand config on each rebuild, so edit it HERE, not in
# the KDE Connect settings (changes there are overwritten).
#
# Clipboard: PC -> phone is automatic. Phone -> PC automatic needs Android
# to let KDE Connect read the clipboard in the background, which it only
# does with log access granted over ADB (done 2026-12-24, MANUAL-CHANGES.md):
#   adb shell pm grant org.kde.kdeconnect_tp android.permission.READ_LOGS
#   adb shell appops set org.kde.kdeconnect_tp SYSTEM_ALERT_WINDOW allow
{ lib, pkgs, ... }:
let
  # name shown on the phone -> pc-remote argument
  commands = [
    { id = "lock"; name = "🔒 PC sperren"; }
    { id = "poweroff"; name = "⏻ Herunterfahren (in 60 s)"; }
    { id = "reboot"; name = "🔄 Neu starten (in 60 s)"; }
    { id = "cancel"; name = "✋ Herunterfahren abbrechen"; }
    { id = "suspend"; name = "🌙 Standby (aufwecken nur am PC)"; }
    { id = "awake"; name = "☕ Wach bleiben an / aus (kein Auto-Standby)"; }
    { id = "mute"; name = "🔇 PC-Ton stumm / an"; }
    { id = "mic"; name = "🎙 Mikro stumm / an"; }
    { id = "screenshot"; name = "📸 Screenshot ans Handy"; }
    { id = "clip"; name = "🎬 Clip speichern (letzte 10 min)"; }
    { id = "aids-pc"; name = "🦻 Hörgeräte an den PC"; }
    { id = "aids-phone"; name = "📱 Hörgeräte ans Handy"; }
  ];

  hearingAid = "80:28:3C:E8:C5:96"; # same as in bluetooth.nix
  bin = "/etc/profiles/per-user/simon/bin";
  hyprctl = "/run/current-system/sw/bin/hyprctl";
  wpctl = "/run/current-system/sw/bin/wpctl";
  systemctl = "/run/current-system/sw/bin/systemctl";

  # Screenshot that sees through the lock screen: a normal screenshot shows
  # what is on the monitors, i.e. hyprlock. Instead every window on the
  # monitors' active workspaces is captured on its own (grim -T, Hyprland's
  # toplevel image capture, which renders the window itself) and put back at
  # its place on a black canvas. No bar/wallpaper, otherwise like the screen.
  # Windows are matched by app id + title (lswt <-> hyprctl clients).
  behindLock = pkgs.writeShellScript "screenshot-behind-lock" ''
    set -u
    out=$1
    jq=${pkgs.jq}/bin/jq
    magick=${pkgs.imagemagick}/bin/magick
    tmp=$(${pkgs.coreutils}/bin/mktemp -d)
    trap '${pkgs.coreutils}/bin/rm -rf "$tmp"' EXIT
    mons=$(${hyprctl} monitors -j)
    clients=$(${hyprctl} clients -j)
    tops=$(${pkgs.lswt}/bin/lswt -j)
    # canvas = bounding box of all monitors (logical pixels)
    size=$(echo "$mons" | $jq -r '"\([.[] | .x + (.width / .scale | floor)] | max)x\([.[] | .y + (.height / .scale | floor)] | max)"')
    set -- -size "$size" xc:black
    n=0
    # visible windows: on a monitor's active workspace, tiled first, floating on top
    while IFS=$'\t' read -r class title x y w h; do
      id=$(echo "$tops" | $jq -r --arg c "$class" --arg t "$title" \
        'first(.toplevels[] | select(."app-id" == $c and .title == $t) | .identifier) // empty')
      [ -n "$id" ] || continue
      n=$((n + 1))
      ${bin}/grim -T "$id" "$tmp/$n.png" 2>/dev/null || continue
      set -- "$@" "(" "$tmp/$n.png" -resize "''${w}x''${h}!" ")" -geometry "+''${x}+''${y}" -composite
    done < <(echo "$clients" | $jq -r --argjson m "$mons" '
      ($m | map(.activeWorkspace.id)) as $ws
      | map(select(.mapped and (.hidden | not) and (.workspace.id as $w | $ws | index($w))))
      | sort_by(.floating)[]
      | [.class, .title, .at[0], .at[1], .size[0], .size[1]] | @tsv')
    $magick "$@" "$out"
  '';

  pcRemote = pkgs.writeShellScriptBin "pc-remote" ''
    set -u
    # tell the phone (and the PC) what happened
    say() {
      ${bin}/notify-send -a "Fernsteuerung" "$1" 2>/dev/null
      for d in $(${bin}/kdeconnect-cli -a --id-only 2>/dev/null); do
        ${bin}/kdeconnect-cli -d "$d" --ping-msg "PC: $1" >/dev/null 2>&1
      done
    }
    power() { # delayed, so a mistap can be cancelled
      ${systemctl} --user stop pc-remote-power.timer 2>/dev/null
      ${pkgs.systemd}/bin/systemd-run --user --unit=pc-remote-power --on-active=60 \
        ${systemctl} "$1" >/dev/null && say "$2 in 60 Sekunden (abbrechen: Herunterfahren abbrechen)"
    }
    case "''${1:-}" in
      lock)       ${hyprctl} dispatch 'hl.dsp.exec_cmd("pidof hyprlock || hyprlock")' >/dev/null && say "gesperrt" ;;
      poweroff)   power poweroff "Fährt herunter" ;;
      reboot)     power reboot "Startet neu" ;;
      cancel)     if ${systemctl} --user stop pc-remote-power.timer 2>/dev/null; then say "abgebrochen"; else say "nichts zum Abbrechen"; fi ;;
      suspend)    say "geht in Standby"; ${pkgs.coreutils}/bin/sleep 2; ${systemctl} suspend ;;
      awake)      say "$(${bin}/wach-bleiben toggle)" ;;
      mute)       ${wpctl} set-mute @DEFAULT_AUDIO_SINK@ toggle
                  if ${wpctl} get-volume @DEFAULT_AUDIO_SINK@ | ${pkgs.gnugrep}/bin/grep -q MUTED; then say "Ton stumm"; else say "Ton an"; fi ;;
      mic)        ${wpctl} set-mute @DEFAULT_AUDIO_SOURCE@ toggle
                  if ${wpctl} get-volume @DEFAULT_AUDIO_SOURCE@ | ${pkgs.gnugrep}/bin/grep -q MUTED; then say "Mikro stumm"; else say "Mikro an"; fi ;;
      screenshot) f="$HOME/Pictures/Screenshots/fernsteuerung-$(${pkgs.coreutils}/bin/date +%F_%H-%M-%S).png"
                  ${pkgs.coreutils}/bin/mkdir -p "''${f%/*}"
                  if ${pkgs.procps}/bin/pidof hyprlock >/dev/null; then
                    shot() { ${behindLock} "$1"; }   # locked: windows behind the lock
                  else
                    shot() { ${bin}/grim "$1"; }
                  fi
                  if shot "$f"; then
                    for d in $(${bin}/kdeconnect-cli -a --id-only 2>/dev/null); do
                      ${bin}/kdeconnect-cli -d "$d" --share "$f" >/dev/null 2>&1
                    done
                  else say "Screenshot fehlgeschlagen"; fi ;;
      clip)       if ${bin}/clip save >/dev/null 2>&1; then say "Clip gespeichert"; else say "Clip fehlgeschlagen"; fi ;;
      aids-pc)    if ${bin}/hearing-aids-connect | ${pkgs.gnugrep}/bin/grep -q '^OK'; then say "Hörgeräte am PC"; else say "Hörgeräte: Verbinden fehlgeschlagen"; fi ;;
      aids-phone) ${pkgs.bluez}/bin/bluetoothctl disconnect ${hearingAid} >/dev/null 2>&1; say "Hörgeräte vom PC getrennt" ;;
      *)          echo "usage: pc-remote ${lib.concatMapStringsSep "|" (c: c.id) commands}"; exit 1 ;;
    esac
  '';

  # KDE Connect's runcommand plugin: {"<key>": {"name": ..., "command": ...}}
  commandsJson = builtins.toJSON (builtins.listToAttrs (map (c: {
    name = c.id;
    value = { name = c.name; command = "${bin}/pc-remote ${c.id}"; };
  }) commands));
in
{
  services.kdeconnect = {
    enable = true;
    indicator = true;
  };

  home.packages = [ pcRemote ];

  # Qt reads @ByteArray(...) as Latin-1, so umlauts/emoji go in as \uXXXX
  # (jq -a); then quotes and backslashes escaped for the ini file.
  # kdeconnectd only reads the list at start: restarted when it changed.
  home.activation.kdeconnectCommands = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    json=$(${pkgs.jq}/bin/jq -ac . ${pkgs.writeText "kdeconnect-commands.json" commandsJson} \
      | ${pkgs.gnused}/bin/sed 's/\\/\\\\/g; s/"/\\"/g')
    wanted=$(printf '[General]\ncommands="@ByteArray(%s)"' "$json")
    changed=""
    for dev in "$HOME"/.config/kdeconnect/*/; do
      [ -d "$dev" ] || continue
      case "$(basename "$dev")" in *[!0-9a-f_]*) continue ;; esac  # device dirs only
      file="$dev/kdeconnect_runcommand/config"
      [ "$(cat "$file" 2>/dev/null)" = "$wanted" ] && continue
      run mkdir -p "$dev/kdeconnect_runcommand"
      run sh -c 'printf "%s\n" "$1" > "$2"' _ "$wanted" "$file"
      changed=1
    done
    if [ -n "$changed" ]; then
      run ${pkgs.systemd}/bin/systemctl --user try-restart kdeconnect.service || true
    fi
  '';
}
