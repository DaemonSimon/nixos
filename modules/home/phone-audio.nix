# modules/home/phone-audio.nix
# Phone sound through the PC: while the hearing aids are connected to this
# PC, everything the phone (Pixel) plays is pulled over ADB with scrcpy and
# mixed into the PC's sound on the hearing aids. So at the desk the aids
# never have to switch to the phone; PC and phone are heard at the same time.
#
#   phone-audio   user service, log: journalctl --user -u phone-audio
#
# How it works (script below, loops forever):
#   - Hearing aids' PipeWire output missing -> forward nothing. The phone
#     then plays on its own again (otherwise its sound would go to the PC
#     and be lost, e.g. when the aids are on the phone in the kitchen).
#   - Phone over USB cable preferred, else over Wi-Fi, found by mDNS and
#     connected with `adb connect`: wireless debugging (its port changes) or
#     port 5555, which Shizuku opens once it started (after a phone restart:
#     start Shizuku, nothing else).
#   - scrcpy --audio-source=output: whole phone output, phone itself silent
#     while forwarding. Plays straight into the aids' output (PULSE_SINK),
#     never into a speaker.
#
# Not forwarded: phone calls (Android does not hand call audio to apps).
# Lag about 50-100 ms.
#
# One-time setup on the phone (stays after that):
#   Developer options -> Wireless debugging on (Shizuku keeps it on), then
#   "Pair device with pairing code" and on the PC:
#     adb pair <ip>:<pairing port> <code>
#   The PC's ADB key is ~/.android/adbkey (not in the config: after a
#   reinstall adb makes a new one, then pair the phone again).
{ pkgs, ... }:
let
  hearingAid = "80:28:3C:E8:C5:96"; # same as in bluetooth.nix

  adb = "${pkgs.android-tools}/bin/adb";
  awk = "${pkgs.gawk}/bin/awk";
  pactl = "${pkgs.pulseaudio}/bin/pactl";

  phoneAudio = pkgs.writeShellScript "phone-audio" ''
    set -u
    sinkPrefix="bluez_output.$(echo "${hearingAid}" | ${pkgs.coreutils}/bin/tr : _)"
    log() { echo "phone-audio: $1"; }

    aids_sink() {
      ${pactl} list sinks short 2>/dev/null \
        | ${awk} -v p="$sinkPrefix" 'index($2, p) == 1 { print $2; exit }'
    }

    # Serial of a ready phone: USB first, then one already on Wi-Fi.
    phone() {
      ${adb} devices -l 2>/dev/null | ${awk} '
        NR > 1 && $2 == "device" { if (/ usb:/) { print $1; found = 1; exit } if (!any) any = $1 }
        END { if (!found && any) print any }'
    }

    # Connect every phone seen on the network: wireless debugging (port
    # changes) or the fixed port 5555 that Shizuku opens after it started.
    wifi_connect() {
      ${adb} mdns services 2>/dev/null | ${awk} '$2 ~ /^_adb-tls-connect|^_adb\._tcp/ { print $3 }' \
        | while read -r hostport; do
            ${adb} connect "$hostport" >/dev/null 2>&1
          done
    }

    ${adb} start-server >/dev/null 2>&1
    was=""
    while true; do
      sink=$(aids_sink)
      if [ -z "$sink" ]; then
        [ "$was" != idle ] && log "hearing aids not on the PC, not forwarding"
        was=idle; ${pkgs.coreutils}/bin/sleep 5; continue
      fi

      serial=$(phone)
      if [ -z "$serial" ]; then
        wifi_connect
        serial=$(phone)
      fi
      if [ -z "$serial" ]; then
        [ "$was" != nophone ] && log "phone not reachable (cable or wireless debugging)"
        was=nophone; ${pkgs.coreutils}/bin/sleep 10; continue
      fi

      log "forwarding $serial -> $sink"
      was=fwd
      PULSE_SINK="$sink" ${pkgs.scrcpy}/bin/scrcpy -s "$serial" \
        --no-video --no-window --no-control \
        --audio-source=output --require-audio \
        --audio-codec=opus --audio-bit-rate=256K --audio-buffer=60 &
      pid=$!
      # Stop as soon as the aids leave the PC: the phone plays itself again.
      while kill -0 "$pid" 2>/dev/null; do
        [ "$(aids_sink)" = "$sink" ] || { log "hearing aids gone, stopping"; kill "$pid"; break; }
        ${pkgs.coreutils}/bin/sleep 3
      done
      wait "$pid" 2>/dev/null
      ${pkgs.coreutils}/bin/sleep 3
    done
  '';
in
{
  home.packages = [ pkgs.android-tools pkgs.scrcpy ];

  systemd.user.services.phone-audio = {
    Unit = {
      Description = "Forward the phone's sound to the hearing aids via the PC";
      After = [ "pipewire-pulse.service" ];
    };
    Service = {
      ExecStart = "${phoneAudio}";
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
