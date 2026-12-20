# modules/nixos/traffic-shaping.nix
# Anti-bufferbloat limiter with a start burst. When this PC streams or downloads
# at full speed, the FritzBox queue fills up and everyone else on the network
# (Fortnite!) gets ping spikes. The router can't be configured, so this PC
# shapes its own internet traffic: the queue then builds up here, where CAKE
# keeps it short, and the router keeps headroom for other devices.
#
# So that normal use stays instant: every load gets ~`burstSeconds` of full line
# speed first (a page, the start of a YouTube video), then it is capped at
# downCap/upCap. The burst refills by itself while less than the cap is used.
# Implemented with an HTB class (rate = cap, burst = the extra bytes) and CAKE
# underneath for fair, short queues. Home network traffic (Sunshine, KDE
# Connect, ...) bypasses the limiter.
#
# Off by default (not started at boot). Toggled from the quickshell bar
# (bar/TrafficShaping.qml) and by the Discord bot (modules/home/limiter-bot.nix)
# via `systemctl start|stop traffic-shaping`; the polkit rule below lets simon
# do exactly that without a password prompt.
{ pkgs, ... }:
let
  # Wired interface to the FritzBox (`ip -br link`) and the home network behind it
  iface = "enp10s0";
  lan = "192.168.178.0/23";
  # Helper interface that incoming traffic is redirected to, so it can be shaped too
  ifb = "ifb-shape";

  # Mbit/s. Line as reported by the FritzBox (UPnP): 103 down, 53 up.
  # Caps: with 85 down there were still spikes (spike tracker), so 70.
  lineDown = 103; downCap = 70;
  lineUp = 53; upCap = 45;
  burstSeconds = 1;

  # extra bytes allowed above the cap = (line - cap) * seconds, Mbit/s -> KB (* 125)
  downBurst = "${toString ((lineDown - downCap) * burstSeconds * 125)}kb";
  upBurst = "${toString ((lineUp - upCap) * burstSeconds * 125)}kb";

  tc = "${pkgs.iproute2}/bin/tc";
  ip = "${pkgs.iproute2}/bin/ip";

  # Back to the kernel default (fq_codel, no limit). Every step may fail if
  # start only got halfway, so nothing here aborts.
  stop = pkgs.writeShellScript "traffic-shaping-stop" ''
    ${tc} qdisc del dev ${iface} ingress 2>/dev/null
    ${tc} qdisc del dev ${iface} root 2>/dev/null
    ${ip} link del ${ifb} 2>/dev/null
    exit 0
  '';

  start = pkgs.writeShellScript "traffic-shaping-start" ''
    ${stop}
    set -e
    # Upload: home network (1:20) unlimited, internet (1:10) capped with burst
    ${tc} qdisc add dev ${iface} root handle 1: htb default 10
    ${tc} class add dev ${iface} parent 1: classid 1:10 htb rate ${toString upCap}mbit ceil ${toString upCap}mbit burst ${upBurst} cburst ${upBurst} quantum 1514
    ${tc} class add dev ${iface} parent 1: classid 1:20 htb rate 10gbit quantum 1514
    ${tc} qdisc add dev ${iface} parent 1:10 handle 10: cake unlimited
    ${tc} qdisc add dev ${iface} parent 1:20 handle 20: fq_codel
    ${tc} filter add dev ${iface} parent 1: protocol ip prio 1 u32 match ip dst ${lan} flowid 1:20

    # Download: home network passes, the rest goes through the ifb, capped with burst
    ${ip} link add ${ifb} type ifb
    ${ip} link set ${ifb} up
    ${tc} qdisc add dev ${iface} handle ffff: ingress
    ${tc} filter add dev ${iface} parent ffff: protocol ip prio 1 u32 match ip src ${lan} action pass
    ${tc} filter add dev ${iface} parent ffff: prio 2 matchall action mirred egress redirect dev ${ifb}
    ${tc} qdisc add dev ${ifb} root handle 1: htb default 10
    ${tc} class add dev ${ifb} parent 1: classid 1:10 htb rate ${toString downCap}mbit ceil ${toString downCap}mbit burst ${downBurst} cburst ${downBurst} quantum 1514
    ${tc} qdisc add dev ${ifb} parent 1:10 handle 10: cake unlimited ingress
  '';
in
{
  systemd.services.traffic-shaping = {
    description = "CAKE limiter with start burst against ping spikes on the home network";
    after = [ "network.target" ];
    # no wantedBy: only runs when switched on from the bar or by the bot
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = start;
      ExecStop = stop;
      ExecStopPost = stop; # also cleans up if start failed halfway
    };
  };

  # simon may start/stop exactly this unit without a password (bar toggle, bot)
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "traffic-shaping.service" &&
          subject.user == "simon") {
        var verb = action.lookup("verb");
        if (verb == "start" || verb == "stop") return polkit.Result.YES;
      }
    });
  '';
}
