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

  // ---- background update via systemd unit nixos-update ----
  property bool popupOpen: false
  property bool logOpen: false
  property string activeState: "inactive"
  property string result: "success"
  property string logText: ""
  property bool wasRunning: false
  readonly property bool running: activeState === "activating" || activeState === "active"
  readonly property bool failed: activeState === "failed" || (!running && result !== "success")
  readonly property bool finished: !running && !failed && logText.indexOf("== Summary") >= 0
  readonly property int step: {
    const m = logText.match(/== \d\/7/g);
    return m ? parseInt(m[m.length - 1].substring(3)) : 0;
  }
  readonly property var stepPct: [0, 5, 15, 55, 80, 85, 95, 98]
  readonly property int percent: finished ? 100 : (running || failed ? stepPct[step] : 0)
  readonly property var summaryLines: {
    const i = logText.lastIndexOf("== Summary");
    return i < 0 ? [] : logText.substring(i).split("\n").slice(1).filter(l => l.trim() !== "");
  }
  readonly property bool showButton: updateDue || reboot || running || failed

  Process {
    id: statusProc
    command: ["sh", "-c",
      "systemctl show -p ActiveState -p Result nixos-update.service; echo '---'; tail -n 300 /var/log/nixos-update.log 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        const i = text.indexOf("---\n");
        const head = i < 0 ? text : text.substring(0, i);
        root.logText = i < 0 ? "" : text.substring(i + 4);
        for (const l of head.split("\n")) {
          if (l.startsWith("ActiveState=")) root.activeState = l.substring(12);
          else if (l.startsWith("Result=")) root.result = l.substring(7);
        }
        if (root.wasRunning && !root.running) {
          root.refresh();
          root.previewChanges = []; root.previewTotal = 0; root.previewTime = 0;
          delProc.running = true;
        }
        root.wasRunning = root.running;
      }
    }
  }

  Timer {
    interval: (root.running || root.popupOpen || root.logOpen) ? 2000 : 60000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!statusProc.running) statusProc.running = true
  }

  // ---- preview of the biggest changes (update-preview script, cached json) ----
  property var previewChanges: []
  property int previewTotal: 0
  property real previewTime: 0
  readonly property bool previewRunning: previewProc.running

  Process {
    id: previewRead
    command: ["sh", "-c", "cat \"${XDG_CACHE_HOME:-$HOME/.cache}/update-preview.json\" 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const j = JSON.parse(text);
          root.previewChanges = j.changes || [];
          root.previewTotal = j.total || 0;
          root.previewTime = j.generated || 0;
        } catch (e) { root.previewChanges = []; root.previewTotal = 0; root.previewTime = 0; }
        if (root.updateDue && !root.running && !previewProc.running
            && (root.previewTime === 0 || Date.now() / 1000 - root.previewTime > 86400))
          previewProc.running = true;
      }
    }
  }
  Process {
    id: previewProc
    command: ["update-preview"]
    onRunningChanged: if (!running) previewRead.running = true
  }
  function loadPreview() { if (!previewRead.running && !previewProc.running) previewRead.running = true }
  function refreshPreview() { if (!previewProc.running) previewProc.running = true }
  onUpdateDueChanged: loadPreview()
  Component.onCompleted: loadPreview()

  Process {
    id: delProc
    command: ["sh", "-c", "rm -f \"${XDG_CACHE_HOME:-$HOME/.cache}/update-preview.json\""]
    onRunningChanged: if (!running) root.loadPreview()
  }
  Process { id: startProc; command: ["systemctl", "start", "--no-block", "nixos-update.service"] }

  function runUpdate() {
    if (running || startProc.running) return;
    startProc.running = true;
  }
}
