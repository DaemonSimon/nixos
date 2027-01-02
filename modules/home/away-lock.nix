# modules/home/away-lock.nix
# Is the owner at the PC? He always wears his hearing aids, so their
# Bluetooth signal says where he is (root service bt-rssi in
# modules/nixos/bluetooth.nix writes it to /run/bt-rssi/<address> every 2 s;
# empty = aids not connected to the PC). Keyboard/mouse use is the veto:
# whoever is typing is at the desk, whatever the signal says.
#
#   away-lock   user service, log: journalctl --user -u away-lock
#   hypridle    only marks "no keyboard/mouse input for 60 s" in
#               $XDG_RUNTIME_DIR/away-idle (does NOT lock on idle by itself;
#               ignores video players' idle inhibitors on purpose)
#
# Measured 2026-12-24 (relative values of btmgmt conn-info):
#   at the desk  -8 .. -14, sometimes dips to -22..-25 for a few seconds
#   bathroom     -22 .. -28
#
# Lock (hyprlock, like SUPER+L): signal FAR (-28) or lower for LOCK_SECONDS
# (60 s) in a row AND no input during that time, or WEAK (-20) or lower for
# WEAK_LOCK_SECONDS (5 min) without input; also when the connection drops
# after weak readings and there is no input. A video playing does not stop
# it. Any key/mouse input resets the count. Two levels because leaning back
# in the chair gives -22..-26 (2026-12-28: locked at -22 while he watched a
# video at the desk); real absences locked at -29..-35. After a lock it
# waits until the signal is back to STRONG (-16) before it can lock again.
# Never unlocks.
#
# Aids not connected to the PC (no signal at all): lock after 5 min without
# input (BLIND_LOCK_SECONDS); the aids are taken over at login so this stays
# the exception (first evening: rebooted, aids stayed on the phone, nothing
# locked).
#
# Locking hands the hearing aids to the phone (disconnect from the PC): from
# far away the phone's own link is better and no PC sound reaches them.
# After unlocking (hyprlock gone) they are taken back (hearing-aids-connect).
#
# Long away: no input for STANDBY_SECONDS (1 h) AND the aids away (weak or
# not connected) -> suspend-then-hibernate: standby first (wake with
# keyboard/mouse, back in seconds), after 1 more hour the RAM is written to
# disk and the PC switches off (everything open again after power on). Plain
# standby while hibernation is not set up (modules/nixos/hibernate.nix).
# Not while the network is busy (> BUSY_KIBS = 200 KiB/s in + out, averaged
# over 60 s): any download, Steam, browser, ... (owner's choice: the network
# is the one indicator). Nor while `wach-bleiben an` is set (also a KDE
# Connect command). Checked again every 10 min. Locking happens regardless.
{ pkgs, ... }:
let
  hearingAid = "80:28:3C:E8:C5:96"; # same as in bluetooth.nix
  weak = -20;
  far = -28;
  weakLockSeconds = 5 * 60; # only weak, not far: maybe just leaning back
  strong = -16;
  lockSeconds = 60;
  blindLockSeconds = 5 * 60; # aids not on the PC: lock after 5 min without input
  standbySeconds = 60 * 60;
  idleFile = "/run/user/1000/away-idle"; # exists while there is no input
  stayAwakeFile = "/home/simon/.local/state/away-lock/stay-awake";
  busyKiBs = 200;   # network KiB/s (in + out) from which it counts as a download

  # wach-bleiben an|aus|status: keeps the PC from going to standby while away
  # (e.g. a download over night). Locking still happens.
  stayAwake = pkgs.writeShellScriptBin "wach-bleiben" ''
    f=${stayAwakeFile}
    case "''${1:-status}" in
      an)     ${pkgs.coreutils}/bin/mkdir -p "''${f%/*}" && : > "$f"; echo "Wach bleiben: an (kein Standby, bis 'wach-bleiben aus')" ;;
      aus)    ${pkgs.coreutils}/bin/rm -f "$f"; echo "Wach bleiben: aus (Standby nach 1 h weg wieder erlaubt)" ;;
      toggle) if [ -e "$f" ]; then "$0" aus; else "$0" an; fi ;;
      status) if [ -e "$f" ]; then echo "Wach bleiben: an"; else echo "Wach bleiben: aus"; fi ;;
      *)      echo "usage: wach-bleiben an|aus|toggle|status"; exit 1 ;;
    esac
  '';

  script = pkgs.writeShellScript "away-lock" ''
    file=/run/bt-rssi/${hearingAid}
    date=${pkgs.coreutils}/bin/date
    weak_since="" far_since="" armed=1 last="" handed=0 blind_locked=0
    pidof=${pkgs.procps}/bin/pidof

    # seconds without keyboard/mouse input (0 while in use)
    idle_for() {
      [ -e ${idleFile} ] || { echo 0; return; }
      echo $(( $($date +%s) - $(${pkgs.coreutils}/bin/stat -c %Y ${idleFile}) + 60 ))
    }
    # Prints why the PC must stay on (exit 0), or nothing (exit 1).
    busy() {
      if [ -e ${stayAwakeFile} ]; then echo "Wach bleiben ist an"; return 0; fi
      a=$(net_bytes); ${pkgs.coreutils}/bin/sleep 60; b=$(net_bytes)
      rate=$(( (b - a) / 60 / 1024 ))
      if [ "$rate" -ge ${toString busyKiBs} ]; then echo "Netzwerk aktiv ($rate KiB/s)"; return 0; fi
      return 1
    }
    # received + sent bytes of the real network cards (no lo / VPN)
    net_bytes() {
      ${pkgs.gawk}/bin/awk -F'[: ]+' '$2 ~ /^(en|wl|eth)/ { sum += $3 + $11 } END { print sum + 0 }' /proc/net/dev
    }
    lock() {
      echo "away-lock: $1, locking, hearing aids to the phone"
      /run/current-system/sw/bin/hyprctl dispatch 'hl.dsp.exec_cmd("pidof hyprlock || hyprlock")' >/dev/null
      # The phone then plays on the aids directly, phone-audio.nix stops
      # forwarding, PC sound goes to the silent output.
      ${pkgs.bluez}/bin/bluetoothctl disconnect ${hearingAid} >/dev/null 2>&1
      armed=0 weak_since="" far_since="" handed=1
    }

    # Login: take the hearing aids over, so there is a signal to judge by.
    if [ -z "$(${pkgs.coreutils}/bin/cat "$file" 2>/dev/null)" ]; then
      ( ${pkgs.coreutils}/bin/sleep 15
        if /etc/profiles/per-user/simon/bin/hearing-aids-connect | ${pkgs.gnugrep}/bin/grep -q '^OK'; then
          echo "away-lock: login, hearing aids connected"
        else
          echo "away-lock: login, hearing aids not reachable (off, or Stream Deck key later)"
        fi ) &
    fi

    while true; do
      now=$($date +%s)
      idle=$(idle_for)
      rssi=$(${pkgs.coreutils}/bin/cat "$file" 2>/dev/null)

      # Unlocked at the PC again: take the aids back from the phone.
      if [ "$handed" = 1 ] && ! $pidof hyprlock >/dev/null; then
        handed=0
        if /etc/profiles/per-user/simon/bin/hearing-aids-connect | ${pkgs.gnugrep}/bin/grep -q '^OK'; then
          echo "away-lock: unlocked, hearing aids back on the PC"
        else
          echo "away-lock: unlocked, taking the hearing aids back failed (Stream Deck key)"
        fi
      fi

      # how long the signal has been weak without a key/mouse press
      if [ "$idle" -lt 4 ]; then
        weak_since="" far_since=""                     # in use: at the desk
      elif [ -n "$rssi" ] && [ "$rssi" -le ${toString weak} ]; then
        [ -n "$weak_since" ] || weak_since=$now
        if [ "$rssi" -le ${toString far} ]; then
          [ -n "$far_since" ] || far_since=$now
        else
          far_since=""
        fi
      elif [ -n "$rssi" ]; then
        weak_since="" far_since=""
      fi
      [ -n "$rssi" ] && [ "$rssi" -ge ${toString strong} ] && [ "$armed" = 0 ] && { armed=1; echo "away-lock: back ($rssi)"; }

      # No hearing aids on the PC = no signal: then only the input decides.
      # Sound only ever plays on the aids, so nobody is watching anything here.
      [ "$idle" -lt 4 ] && blind_locked=0
      if [ -z "$rssi" ] && [ "$handed" = 0 ] && [ "$blind_locked" = 0 ] \
         && [ "$idle" -ge ${toString blindLockSeconds} ] && ! $pidof hyprlock >/dev/null; then
        echo "away-lock: hearing aids not on the PC and no input for $((idle / 60)) min, locking"
        /run/current-system/sw/bin/hyprctl dispatch 'hl.dsp.exec_cmd("pidof hyprlock || hyprlock")' >/dev/null
        blind_locked=1
      fi

      if [ "$armed" = 1 ]; then
        if [ -n "$far_since" ] && [ $((now - far_since)) -ge ${toString lockSeconds} ] \
           && [ "$idle" -ge ${toString lockSeconds} ]; then
          lock "signal $rssi for $((now - far_since)) s, no input"
        elif [ -n "$weak_since" ] && [ $((now - weak_since)) -ge ${toString weakLockSeconds} ] \
           && [ "$idle" -ge ${toString weakLockSeconds} ]; then
          lock "signal weak ($rssi) for $((now - weak_since)) s, no input"
        elif [ -z "$rssi" ] && [ -n "$last" ] && [ "$last" -le ${toString weak} ] \
           && [ "$idle" -ge 20 ]; then
          lock "connection lost after $last, no input"
        fi
      fi

      # gone for hours: standby, then off (unless something is still working)
      if [ "$idle" -ge ${toString standbySeconds} ] \
         && { [ -z "$rssi" ] || [ "$rssi" -le ${toString weak} ]; } \
         && [ "$now" -ge "''${next_sleep_check:-0}" ]; then
        if reason=$(busy); then
          [ "$reason" != "''${last_reason:-}" ] && echo "away-lock: away for $((idle / 60)) min, but no standby: $reason"
          last_reason=$reason
          next_sleep_check=$((now + 600))        # look again in 10 min
        else
          last_reason=""
          mode=suspend
          can=$(${pkgs.systemd}/bin/busctl call org.freedesktop.login1 /org/freedesktop/login1 \
            org.freedesktop.login1.Manager CanSuspendThenHibernate 2>/dev/null)
          # only when the boot can really find the image (modules/nixos/hibernate.nix)
          # and never after a kernel update before the reboot: the next boot
          # would run another kernel, which cannot load the image
          [ "$can" = 's "yes"' ] && [ -e /run/hibernate-ok ] \
            && [ "$(${pkgs.coreutils}/bin/readlink -f /run/booted-system/kernel)" = "$(${pkgs.coreutils}/bin/readlink -f /run/current-system/kernel)" ] \
            && mode=suspend-then-hibernate
          echo "away-lock: no input for $((idle / 60)) min and hearing aids away: $mode"
          /run/current-system/sw/bin/systemctl "$mode"
          ${pkgs.coreutils}/bin/sleep 60   # let the resume settle before judging again
        fi
      fi

      last=$rssi
      ${pkgs.coreutils}/bin/sleep 2
    done
  '';
in
{
  home.packages = [ stayAwake ];

  # Input idle marker only. Inhibitors ignored: a video playing must not
  # count as "someone is here" (owner's wish).
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        ignore_dbus_inhibit = true;
        ignore_systemd_inhibit = true;
        ignore_wayland_inhibit = true;
      };
      listener = [{
        timeout = 60;
        on-timeout = "${pkgs.coreutils}/bin/touch ${idleFile}";
        on-resume = "${pkgs.coreutils}/bin/rm -f ${idleFile}";
      }];
    };
  };

  systemd.user.services.away-lock = {
    Unit = {
      Description = "Lock the screen when the hearing aids (= owner) leave the PC";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Restart = "always";
      RestartSec = 5;
      # hyprlock is started through Hyprland (like the SUPER+L bind), so it
      # does not belong to this service and is never stopped together with it.
      ExecStart = "${script}";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
