pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Anti-ping-spike switch: is traffic-shaping.service (modules/nixos/traffic-shaping.nix) active?
// Click toggles it; polkit allows start/stop without a password.
// While the brother has booked a window via the Discord bot (modules/home/limiter-bot.nix)
// the switch is locked: a click opens LimiterPopup.qml instead, which can override.
Singleton {
  id: root

  property bool active: false
  property bool locked: false
  property string lockWindow: ""   // e.g. "19:00-20:00"
  property bool popupOpen: false

  readonly property string lockPath: Quickshell.env("HOME") + "/.local/state/limiter-bot/lock"

  Process {
    id: checkProc
    command: ["systemctl", "is-active", "--quiet", "traffic-shaping"]
    running: true
    onExited: (code) => root.active = code === 0
  }

  // lock file: "HH:MM-HH:MM\n<id>\n<end epoch>", written by the bot
  Process {
    id: lockProc
    command: ["cat", root.lockPath]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const l = text.trim().split("\n");
        const end = parseInt(l[2]);
        root.locked = l.length >= 3 && !isNaN(end) && Date.now() / 1000 < end;
        root.lockWindow = root.locked ? l[0] : "";
        if (!root.locked) root.popupOpen = false;
      }
    }
  }

  Process {
    id: toggleProc
    running: false
    onExited: { checkProc.running = true; lockProc.running = true; }
  }

  Timer {
    interval: 5000
    running: true
    repeat: true
    onTriggered: {
      if (!checkProc.running) checkProc.running = true;
      if (!lockProc.running) lockProc.running = true;
    }
  }

  function toggle() {
    if (toggleProc.running) return;
    toggleProc.command = ["systemctl", root.active ? "stop" : "start", "traffic-shaping"];
    toggleProc.running = true;
  }

  // bar click: locked + on -> ask first; otherwise just toggle
  function click() {
    if (root.locked && root.active) root.popupOpen = true;
    else root.toggle();
  }

  function override() {
    root.popupOpen = false;
    if (toggleProc.running) return;
    toggleProc.command = ["limiter-override"];
    toggleProc.running = true;
  }
}
