pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Live spike status for the bar, read from the spike tracker's RAM log
// (modules/home/spike-tracker.nix): last 3 seconds of AWS-Frankfurt ping and own traffic.
Singleton {
  id: root

  // keep in step with spikeMs / heavyDown / heavyUp in spike-tracker.nix
  readonly property real spikeMs: 40
  readonly property real heavyDown: 50
  readonly property real heavyUp: 25

  property bool running: false      // tracker log is fresh
  property string ping: "–"         // latest AWS ping in ms, or "–"
  property bool spike: false        // a spike in the last 3 s
  property bool byMe: false         // ...while this PC was loading heavily
  property real down: 0
  property real up: 0

  readonly property string logPath: Quickshell.env("XDG_RUNTIME_DIR") + "/spike-tracker/raw.csv"

  Process {
    id: proc
    command: ["tail", "-n", "3", root.logPath]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const rows = text.trim().split("\n").filter(l => l.length > 0).map(l => l.split(","));
        if (rows.length === 0 || rows[0].length < 7) { root.running = false; root.ping = "–"; root.spike = false; root.byMe = false; return; }
        const last = rows[rows.length - 1];
        // stale log (tracker stopped): older than 5 s
        const age = (Date.now() - new Date(last[0]).getTime()) / 1000;
        root.running = age < 5;
        root.ping = last[2] === "-" ? "–" : String(Math.round(parseFloat(last[2])));
        let spike = false, d = 0, u = 0;
        for (const r of rows) {
          if (r[2] === "-" || parseFloat(r[2]) > root.spikeMs) spike = true;
          d = Math.max(d, parseFloat(r[4]) || 0);
          u = Math.max(u, parseFloat(r[5]) || 0);
        }
        root.down = d; root.up = u;
        root.spike = root.running && spike;
        root.byMe = root.spike && (d >= root.heavyDown || u >= root.heavyUp);
      }
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    onTriggered: if (!proc.running) proc.running = true
  }
}
