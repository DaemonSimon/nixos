pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Sunshine status: service running? client streaming right now?
// Streaming = last "CLIENT CONNECTED/DISCONNECTED" log line of the current run.
Singleton {
  id: root

  property bool active: false
  property bool streaming: false

  Process {
    id: proc
    command: ["sh", "-c",
      "systemctl --user is-active --quiet sunshine || { echo off; exit 0; }; " +
      "id=$(systemctl --user show -p InvocationID --value sunshine); " +
      "l=$(journalctl --user \"_SYSTEMD_INVOCATION_ID=$id\" -o cat --no-pager 2>/dev/null | grep -E 'CLIENT (CONNECTED|DISCONNECTED)' | tail -1); " +
      "case \"$l\" in *'CLIENT CONNECTED'*) echo live;; *) echo idle;; esac"]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const s = text.trim();
        root.active = s === "idle" || s === "live";
        root.streaming = s === "live";
      }
    }
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    onTriggered: if (!proc.running) proc.running = true
  }

  function stop() {
    Quickshell.execDetached(["systemctl", "--user", "stop", "sunshine"]);
    root.active = false;
    root.streaming = false;
  }
}
