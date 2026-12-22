# modules/home/vesktop-activity.nix
# Shows you as "online" in Discord while you use the PC, like the Windows app.
#
# Fixes: Vesktop runs Discord's web client, which only counts clicks, scrolls
# and key presses inside its own window. Working in another window looks like
# "away" to Discord. (Discord's own desktop app asks the OS for the idle time
# instead; Electron's getSystemIdleTime() always says 0 on Hyprland, so that
# route is closed.)
#
# How: swayidle asks Hyprland (ext-idle-notify) whether mouse or keyboard was
# used in the last `idleAfter` seconds. While you are active, this service
# calls the bridge's /active endpoint (vesktop.nix) every `pingEvery` seconds,
# which Discord takes as a scroll in its window. Nothing is logged or stored
# except one flag file in $XDG_RUNTIME_DIR.
#
# When you are gone, the pings stop and Discord's own idle timer (CustomIdle
# plugin in Vencord: away after 60 min, "Welcome back" button) takes over.
{ pkgs, ... }:

let
  idleAfter = 60; # seconds without input that count as "not at the PC"
  pingEvery = 30; # seconds between pings while active
  bridgeUrl = "http://127.0.0.1:6459/active"; # vencord-bridge.js, see vesktop.nix

  curl = "${pkgs.curl}/bin/curl";

  activityPinger = pkgs.writeShellScript "vesktop-activity" ''
    set -u
    flag="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/vesktop-user-active"
    ping() { ${curl} -s -o /dev/null -m 2 ${bridgeUrl} || true; }

    # Starts as "active"; swayidle clears the flag after ${toString idleAfter} s without input.
    touch "$flag"
    ${pkgs.swayidle}/bin/swayidle \
      timeout ${toString idleAfter} "rm -f '$flag'" \
      resume "touch '$flag'; ${curl} -s -o /dev/null -m 2 ${bridgeUrl}" &
    idle_pid=$!
    trap 'kill $idle_pid 2>/dev/null; rm -f "$flag"' EXIT

    while kill -0 $idle_pid 2>/dev/null; do
      [ -e "$flag" ] && ping
      sleep ${toString pingEvery}
    done
    exit 1 # swayidle died -> let systemd restart us
  '';
in
{
  systemd.user.services.vesktop-activity = {
    Unit = {
      Description = "Tell Vesktop/Discord when you are at the PC";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${activityPinger}";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
