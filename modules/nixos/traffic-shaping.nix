# modules/nixos/traffic-shaping.nix
# Anti-bufferbloat switch. When this PC streams or downloads at full speed, the
# FritzBox queue fills up and everyone else on the network (Fortnite!) gets ping
# spikes. The router can't be configured, so this PC shapes its own traffic with
# CAKE to a bit below the line speed: the queue then builds up here, where CAKE
# keeps it short, and the router always has headroom left for other devices.
#
# Off by default (not started at boot). Toggled from the quickshell bar
# (bar/TrafficShaping.qml) via `systemctl start|stop traffic-shaping`; the polkit
# rule below lets simon do exactly that without a password prompt.
{ pkgs, ... }:
let
  # Wired interface to the FritzBox (`ip -br link`)
  iface = "enp10s0";
  # Helper interface that incoming traffic is redirected to, so it can be shaped too
  ifb = "ifb-shape";

  # Line speed as reported by the FritzBox (UPnP): 103 Mbit/s down, 53 Mbit/s up.
  # Shaped to ~85 %. Still spikes -> lower these; speed loss too big -> raise them.
  downRate = "85mbit";
  upRate = "45mbit";

  tc = "${pkgs.iproute2}/bin/tc";
  ip = "${pkgs.iproute2}/bin/ip";

  start = pkgs.writeShellScript "traffic-shaping-start" ''
    set -e
    # Upload: shape outgoing traffic directly on the interface
    ${tc} qdisc replace dev ${iface} root cake bandwidth ${upRate}

    # Download: redirect incoming traffic to the ifb and shape it there
    ${ip} link add ${ifb} type ifb 2>/dev/null || true
    ${ip} link set ${ifb} up
    ${tc} qdisc replace dev ${iface} handle ffff: ingress
    ${tc} filter replace dev ${iface} parent ffff: matchall action mirred egress redirect dev ${ifb}
    ${tc} qdisc replace dev ${ifb} root cake bandwidth ${downRate} ingress
  '';

  # Back to the kernel default (fq_codel, no limit). Every step may fail if
  # start only got halfway, so nothing here aborts.
  stop = pkgs.writeShellScript "traffic-shaping-stop" ''
    ${tc} qdisc del dev ${iface} ingress 2>/dev/null
    ${tc} qdisc del dev ${iface} root 2>/dev/null
    ${ip} link del ${ifb} 2>/dev/null
    exit 0
  '';
in
{
  systemd.services.traffic-shaping = {
    description = "CAKE traffic shaping against ping spikes on the home network";
    after = [ "network.target" ];
    # no wantedBy: only runs when switched on from the bar
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = start;
      ExecStop = stop;
    };
  };

  # simon may start/stop exactly this unit without a password (bar toggle)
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
