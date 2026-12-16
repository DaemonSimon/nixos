pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Update reminder: nixpkgs in /etc/nixos/flake.lock older than maxDays,
// or a new kernel is installed but not booted yet. No network needed.
Singleton {
  id: root

  readonly property int maxDays: 7
  property int days: 0
  property bool reboot: false
  readonly property bool updateDue: days >= maxDays

  Process {
    id: proc
    command: ["sh", "-c",
      "t=$(jq -r '.nodes.nixpkgs.locked.lastModified // 0' /etc/nixos/flake.lock 2>/dev/null || echo 0); " +
      "echo $(( ($(date +%s) - ${t:-0}) / 86400 )); " +
      "[ \"$(readlink /run/booted-system/kernel)\" = \"$(readlink /run/current-system/kernel)\" ] && echo 0 || echo 1"]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const l = text.trim().split("\n");
        root.days = parseInt(l[0]) || 0;
        root.reboot = l[1] === "1";
      }
    }
  }

  Timer {
    interval: 30 * 60 * 1000
    running: true
    repeat: true
    onTriggered: if (!proc.running) proc.running = true
  }

  function refresh() { if (!proc.running) proc.running = true }

  function runUpdate() {
    Quickshell.execDetached(["kitty", "--title", "System-Update", "sh", "-c",
      "sudo update; echo; read -p 'Enter zum Schliessen' _"]);
  }
}
