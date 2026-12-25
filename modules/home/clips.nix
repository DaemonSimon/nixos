# modules/home/clips.nix
# Replay buffer: the last 10 minutes of all three monitors are always kept,
# one key press (Stream Deck "Clip" key, or `clip save`) writes them to
# ~/Videos/Clips. Like ShadowPlay / "Instant Replay".
#
# How: gpu-screen-recorder runs as a user service in replay mode. It encodes
# on the GPU (AMD VCN, AV1), so it costs almost no CPU. The three monitors
# are put side by side into one video at their native resolution (no
# scaling), so you can zoom into text from any screen (mpv.nix).
# The buffer lives in RAM and is capped by a fixed bitrate (see `bitrate`):
# 50 Mbit/s * 600 s is about 3.75 GB. Nothing touches the disk until you
# save (a disk buffer would write ~1.4 TB a day to the SSD).
#
# `clip` (also used by the Stream Deck plugin through flatpak-spawn):
#   clip save    save the buffer, wait until the file is written (exit 1 if not)
#   clip status  "running" / "stopped"
#   clip toggle  stop / start the buffer (e.g. for privacy)
#   clip open    open the newest clip in mpv, 30 s before its end
# After saving, a notification shows the file; its "Ansehen" button opens it.
#
# The KMS capture helper needs a setcap wrapper: modules/nixos/clips.nix.
{ config, pkgs, ... }:

let
  seconds = 600;      # buffer length (10 min)
  fps = 30;
  bitrate = 50000;    # kbit/s, constant -> RAM use is bounded (see above)
  codec = "av1";      # sharper text than hevc at the same bitrate (RDNA3 VCN)
  clipDir = "%h/Videos/Clips"; # %h = home, systemd specifier

  # Monitor layout as in hypr/settings/monitors.lua (name, x offset).
  # Change together with the monitors. Canvas = total width x tallest height.
  monitors = [
    { name = "DP-1"; x = 0; }        # 1920x1200
    { name = "DP-2"; x = 1920; }     # 2560x1440
    { name = "HDMI-A-1"; x = 4480; } # 1920x1200
  ];
  canvas = "6400x1440";

  sources = builtins.concatStringsSep "|"
    (map (m: "monitor:${m.name};x=${toString m.x};y=0;width=0;height=0") monitors); # 0 = original size, no scaling

  # Finds the setcap'd gsr-kms-server in /run/wrappers/bin (its default
  # wrapperDir). Only the very first start, while that wrapper was being
  # created, fell back to a pkexec password prompt.
  gsr = pkgs.gpu-screen-recorder;
  mpv = "${config.programs.mpv.finalPackage}/bin/mpv";
  systemdRun = "${pkgs.systemd}/bin/systemd-run";
  # mpv started as its own transient user unit: gets the session's Wayland
  # environment and outlives the caller (flatpak-spawn, notification).
  openClip = file: ''${systemdRun} --user --collect --quiet ${mpv} --start=-30 "${file}"'';

  service = "clip-replay.service";
  systemctl = "${pkgs.systemd}/bin/systemctl";
  # absolute paths: `clip` is also run through flatpak-spawn with a bare PATH
  coreutils = "${pkgs.coreutils}/bin";
  # touched by onSaved; `clip save` waits for it to change
  savedFlag = "\${XDG_RUNTIME_DIR:-/run/user/$(${coreutils}/id -u)}/clip-saved";

  # Called by gpu-screen-recorder after a save: $1 = file, $2 = type.
  onSaved = pkgs.writeShellScript "clip-saved" ''
    file="$1"
    ${pkgs.coreutils}/bin/touch "${savedFlag}"
    (
      action=$(${pkgs.libnotify}/bin/notify-send -a Clips -i video-x-generic \
        -A open=Ansehen "Clip gespeichert" "$(${pkgs.coreutils}/bin/basename "$file")")
      [ "$action" = open ] && ${openClip "$file"}
    ) >/dev/null 2>&1 &
  '';

  clip = pkgs.writeShellScriptBin "clip" ''
    set -u
    active() { ${systemctl} --user is-active --quiet ${service}; }
    case "''${1:-save}" in
      save)
        active || { echo "Replay-Puffer läuft nicht" >&2; exit 1; }
        flag="${savedFlag}"
        before=$(${coreutils}/stat -c %y "$flag" 2>/dev/null || echo 0)
        ${systemctl} --user kill --kill-whom=main -s SIGUSR1 ${service} || exit 1
        # writing 10 min from RAM takes a few seconds
        for _ in $(${coreutils}/seq 1 120); do
          ${coreutils}/sleep 0.25
          now=$(${coreutils}/stat -c %y "$flag" 2>/dev/null || echo 0)
          [ "$now" != "$before" ] && exit 0
        done
        echo "Clip wurde nicht gespeichert" >&2; exit 1 ;;
      status) active && echo running || echo stopped ;;
      toggle) if active; then ${systemctl} --user stop ${service}; else ${systemctl} --user start ${service}; fi ;;
      open)
        newest=$(${coreutils}/ls -t "$HOME"/Videos/Clips/*.mp4 2>/dev/null | ${coreutils}/head -n 1)
        [ -n "$newest" ] || { echo "Noch kein Clip" >&2; exit 1; }
        ${openClip "$newest"} ;;
      *) echo "usage: clip [save|status|toggle|open]" >&2; exit 2 ;;
    esac
  '';
in
{
  home.packages = [ clip ];

  systemd.user.services.clip-replay = {
    Unit = {
      Description = "Replay buffer: last ${toString seconds} s of all monitors";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${clipDir}";
      ExecStart = builtins.concatStringsSep " " [
        "${gsr}/bin/gpu-screen-recorder"
        "-w '${sources}'"
        "-s ${canvas}"
        "-f ${toString fps}"
        "-r ${toString seconds}"
        "-replay-storage ram"
        "-c mp4 -k ${codec}"
        "-tune quality"
        "-bm cbr -q ${toString bitrate}"
        "-a 'default_output|default_input'" # what you hear + your mic, one track
        "-ac aac"
        "-cursor yes"
        "-v no"
        "-sc ${onSaved}"
        "-o ${clipDir}"
      ];
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
