import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "Hack Nerd Font"
  property string iconFont: "Symbols Nerd Font"
  property bool barVisible: true
  // Only the main monitor shows workspace pills; the side monitors have one workspace each.
  property string mainScreen: "DP-2"

  // Running screen shares (Hyprland "screencast>>STATE,OWNER" events). Counted so that
  // two shares at once don't clear the flag when only one of them stops.
  property int screencasts: 0
  readonly property bool sharing: screencasts > 0

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name !== "screencast") return;
      if (String(event.data).split(",")[0] === "1") root.screencasts++;
      else root.screencasts = Math.max(0, root.screencasts - 1);
    }
  }

  // Apps (lowercase app id) that have at least one window on a scratchpad (special workspace).
  // MPRIS can't say which window is playing (one Firefox process owns all its windows), so
  // while sharing, any player of such an app is treated as possibly coming from the scratchpad.
  readonly property var scratchpadApps: {
    const apps = {};
    for (const t of Hyprland.toplevels.values) {
      if (!t.workspace || !String(t.workspace.name).startsWith("special")) continue;
      const id = t.wayland ? t.wayland.appId : (t.lastIpcObject && t.lastIpcObject.class);
      if (id) apps[String(id).toLowerCase()] = true;
    }
    return apps;
  }

  function fromScratchpad(p) {
    const ids = [p.desktopEntry, p.identity, String(p.dbusName).split(".")[3]];
    return ids.some(id => id && root.scratchpadApps[String(id).toLowerCase()]);
  }

  // MPRIS active player: Firefox only (YouTube); Spotify has its own Stream Deck keys.
  // While sharing, players that might belong to the scratchpad are skipped.
  property var activePlayer: {
    const all = (Mpris.players.values || []).filter(p => String(p.dbusName).startsWith("org.mpris.MediaPlayer2.firefox"));
    if (all.length === 0) return null;
    const players = root.sharing ? all.filter(p => !root.fromScratchpad(p)) : all;
    if (players.length === 0) return null;
    for (const p of players) {
      if (p.playbackState === MprisPlaybackState.Playing) return p;
    }
    return players[0];
  }

  // Connected bluetooth device count
  readonly property int btConnected: {
    let n = 0;
    for (const d of Bluetooth.devices.values) if (d.connected) n++;
    return n;
  }

  IpcHandler {
    target: "bar"
    function toggle(): void { root.barVisible = !root.barVisible; }
  }

  PwObjectTracker {
    objects: [Pipewire.defaultAudioSink]
  }

  // Brightness state
  property real brightnessValue: 0
  property real brightnessMax: 1

  FileView {
    id: brightnessFile
    path: ""
    watchChanges: true
    onFileChanged: brightnessReadProc.running = true
  }

  Process {
    id: brightnessReadProc
    command: ["brightnessctl", "get"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        const val = parseInt(text.trim());
        if (!isNaN(val) && root.brightnessMax > 0)
          root.brightnessValue = val / root.brightnessMax;
      }
    }
  }

  Process {
    id: brightnessSetProc
    running: false
  }

  Process {
    id: backlightDiscovery
    command: ["sh", "-c", "p=$(ls -d /sys/class/backlight/*/brightness 2>/dev/null | head -1); [ -n \"$p\" ] && echo \"$p\" && cat \"${p%brightness}max_brightness\""]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const lines = text.trim().split("\n");
        if (lines.length >= 2) {
          const max = parseInt(lines[1]);
          if (!isNaN(max) && max > 0) root.brightnessMax = max;
          brightnessFile.path = lines[0];
          brightnessReadProc.running = true;
        }
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: barWin
      required property var modelData
      screen: modelData
      visible: root.barVisible

      anchors {
        top: true
        left: true
        right: true
      }

      implicitHeight: 32
      color: root.theme.bgBase

      Item {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10

        // Left section: Time + Workspaces + Now Playing
        Row {
          id: leftSection
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Time
          Rectangle {
            height: 24
            width: timeDate.width + 16
            radius: 12
            color: root.theme.bgSurface

            Row {
              id: timeDate
              anchors.centerIn: parent
              spacing: 8

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ""
                color: root.theme.accentPrimary
                font.pixelSize: 14
                font.family: root.font
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Time.timeString
                color: root.theme.textPrimary
                font.pixelSize: 12
                font.family: root.font
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Time.dateString
                color: root.theme.textSecondary
                font.pixelSize: 12
                font.family: root.font
              }
            }
          }

          // Workspaces (main monitor only)
          Row {
            spacing: 4
            visible: barWin.screen.name === root.mainScreen

            Repeater {
              model: Hyprland.workspaces

              Rectangle {
                id: wsPill
                required property var modelData
                visible: modelData.id > 0 && modelData.monitor !== null && modelData.monitor.name === barWin.screen.name
                readonly property string label: String(modelData.id)
                property bool urgentBlink: false

                Accessible.role: Accessible.Button
                Accessible.name: "Workspace " + label + (modelData.focused ? ", active" : "") + (modelData.urgent ? ", urgent" : "")

                width: modelData.focused ? 32 : 24
                height: 24
                radius: 12
                color: modelData.focused ? root.theme.accentPrimary :
                       modelData.urgent && urgentBlink ? root.theme.accentRed : root.theme.bgSurface

                Behavior on color {
                  ColorAnimation { duration: 150 }
                }

                SequentialAnimation {
                  loops: Animation.Infinite
                  running: wsPill.modelData.urgent && !wsPill.modelData.focused

                  PropertyAction { target: wsPill; property: "urgentBlink"; value: true }
                  PauseAnimation { duration: 500 }
                  PropertyAction { target: wsPill; property: "urgentBlink"; value: false }
                  PauseAnimation { duration: 500 }

                  onStopped: wsPill.urgentBlink = false
                }

                Text {
                  anchors.centerIn: parent
                  text: wsPill.label
                  color: wsPill.modelData.focused ? root.theme.bgBase : root.theme.textPrimary
                  font.pixelSize: 11
                  font.family: root.font
                  font.bold: wsPill.modelData.focused
                }

                MouseArea {
                  anchors.fill: parent
                  onClicked: wsPill.modelData.activate()
                }

                Behavior on width {
                  NumberAnimation { duration: 150 }
                }
              }
            }
          }

          // Now Playing
          Rectangle {
            height: 24
            width: nowPlayingContent.width + 16
            radius: 12
            color: root.theme.bgSurface
            visible: root.activePlayer !== null

            Accessible.role: Accessible.Button
            Accessible.name: {
              if (!root.activePlayer) return "No media";
              const artist = root.activePlayer.trackArtist || "";
              const title = root.activePlayer.trackTitle || "";
              return "Now playing: " + (artist ? artist + " - " : "") + title;
            }

            Row {
              id: nowPlayingContent
              anchors.verticalCenter: parent.verticalCenter
              anchors.left: parent.left
              anchors.leftMargin: 8
              spacing: 6

              Text {
                anchors.verticalCenter: parent.verticalCenter
                // shows the action a click does (like any player): pause while playing, play while paused
                text: root.activePlayer && root.activePlayer.isPlaying ? "󰏤" : "󰐊"
                color: root.theme.accentPrimary
                font.pixelSize: 14
                font.family: root.font
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                  if (!root.activePlayer) return "";
                  const artist = root.activePlayer.trackArtist || "";
                  const title = root.activePlayer.trackTitle || "";
                  return artist ? artist + " - " + title : title;
                }
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 200)
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.activePlayer.togglePlaying()
            }
          }
        }

        // Center section: Window Title (truly centered in bar)
        Item {
          anchors.centerIn: parent
          height: parent.height
          width: Math.max(0, parent.width - 2 * Math.max(leftSection.width, rightSection.width) - 32)

          Text {
            Accessible.role: Accessible.StaticText
            Accessible.name: "Active window: " + text
            // Scratchpad windows (special workspaces) never show their title: the bar is
            // visible in screen shares, unlike the scratchpad itself (see windowrules.lua).
            readonly property var toplevel: Hyprland.activeToplevel
            readonly property bool onScratchpad: !!(toplevel && toplevel.workspace
                && String(toplevel.workspace.name).startsWith("special"))
            text: toplevel && !onScratchpad ? toplevel.title : ""
            color: root.theme.textPrimary
            font.pixelSize: 13
            font.family: root.font
            elide: Text.ElideRight
            width: Math.min(implicitWidth, parent.width)
            anchors.centerIn: parent
          }
        }

        // Right section: System Info + System Tray
        Row {
          id: rightSection
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Update reminder (only shown when an update or reboot is due)
          Rectangle {
            visible: UpdateCheck.showButton
            height: 24
            width: updContent.width + 12
            radius: 12
            color: root.theme.bgSurface

            Accessible.role: Accessible.Button
            Accessible.name: updContent.text

            Text {
              id: updContent
              anchors.centerIn: parent
              text: UpdateCheck.running ? "󰚰 " + UpdateCheck.percent + "%" : UpdateCheck.failed ? "Update fehlgeschlagen" : UpdateCheck.updateDue ? "Update fällig" : "Neustart nötig"
              color: UpdateCheck.failed ? root.theme.accentRed : UpdateCheck.running ? root.theme.accentPrimary : root.theme.textPrimary
              font.pixelSize: 11
              font.family: root.font
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: UpdateCheck.popupOpen = !UpdateCheck.popupOpen
            }
          }

          // Sunshine status (only shown while a client is streaming)
          Rectangle {
            visible: Sunshine.streaming
            height: 24
            width: sunContent.width + 12
            radius: 12
            color: Sunshine.streaming ? root.theme.accentRed : root.theme.bgSurface

            Accessible.role: Accessible.Button
            Accessible.name: Sunshine.streaming ? "Sunshine streaming" : "Sunshine running"

            Text {
              id: sunContent
              anchors.centerIn: parent
              text: Sunshine.streaming ? "● LIVE" : "Sunshine"
              color: Sunshine.streaming ? root.theme.bgBase : root.theme.textMuted
              font.pixelSize: 11
              font.bold: Sunshine.streaming
              font.family: root.font
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: Sunshine.stop()
            }
          }

          // Volume
          Rectangle {
            height: 24
            width: volContent.width + 12
            radius: 12
            color: root.theme.bgSurface

            Accessible.role: Accessible.StaticText
            Accessible.name: {
              const sink = Pipewire.defaultAudioSink;
              if (!sink || !sink.audio) return "Volume";
              if (sink.audio.muted) return "Volume: muted";
              return "Volume: " + Math.round(sink.audio.volume * 100) + "%";
            }

            Row {
              id: volContent
              anchors.centerIn: parent
              spacing: 6

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                  const sink = Pipewire.defaultAudioSink;
                  if (!sink || !sink.audio || sink.audio.muted || sink.audio.volume <= 0) return "󰖁";
                  if (sink.audio.volume < 0.33) return "󰕿";
                  if (sink.audio.volume < 0.66) return "󰖀";
                  return "󰕾";
                }
                color: {
                  const sink = Pipewire.defaultAudioSink;
                  if (!sink || !sink.audio || sink.audio.muted) return root.theme.textMuted;
                  return root.theme.accentPrimary;
                }
                font.pixelSize: 14
                font.family: root.font
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                  const sink = Pipewire.defaultAudioSink;
                  if (!sink || !sink.audio) return "–";
                  if (sink.audio.muted) return "Mute";
                  return Math.round(sink.audio.volume * 100) + "%";
                }
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              acceptedButtons: Qt.LeftButton
              onClicked: {
                const sink = Pipewire.defaultAudioSink;
                if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
              }
              onWheel: (wheel) => {
                const sink = Pipewire.defaultAudioSink;
                if (!sink || !sink.audio) return;
                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                sink.audio.volume = Math.max(0, Math.min(1.5, sink.audio.volume + delta));
              }
            }
          }

          // Brightness
          Rectangle {
            height: 24
            width: brightContent.width + 12
            radius: 12
            color: root.theme.bgSurface
            visible: brightnessFile.path !== ""

            Accessible.role: Accessible.StaticText
            Accessible.name: "Brightness: " + Math.round(root.brightnessValue * 100) + "%"

            Row {
              id: brightContent
              anchors.centerIn: parent
              spacing: 6

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰃠"
                color: root.theme.accentOrange
                font.pixelSize: 14
                font.family: root.font
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.brightnessValue * 100) + "%"
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onWheel: (wheel) => {
                brightnessSetProc.command = wheel.angleDelta.y > 0
                  ? ["brightnessctl", "set", "5%+"]
                  : ["brightnessctl", "set", "5%-"];
                brightnessSetProc.running = true;
              }
            }
          }

          // System Info
          Row {
            id: sysInfo

            spacing: 4

            // Network
            Rectangle {
              height: 24
              width: netContent.width + 12
              radius: 12
              color: root.theme.bgSurface
              Accessible.role: Accessible.StaticText
              Accessible.name: {
                if (SystemInfo.networkType === "ethernet") return "Network: Ethernet"
                if (SystemInfo.networkType === "wifi") return "Network: WiFi " + SystemInfo.networkInfo
                return "Network: Disconnected"
              }

              Row {
                id: netContent
                anchors.centerIn: parent
                spacing: 6

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: {
                    if (SystemInfo.networkType === "ethernet") return "󰈀"
                    if (SystemInfo.networkType === "wifi") return "󰖩"
                    return "󰖪"
                  }
                  color: SystemInfo.networkType === "disconnected" ? root.theme.textMuted : root.theme.accentGreen
                  font.pixelSize: 14
                  font.family: root.font
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: SystemInfo.networkInfo
                  color: root.theme.textPrimary
                  font.pixelSize: 11
                  font.family: root.font
                }
              }
            }
          }

          // Anti-ping-spike switch (traffic shaping on/off, muted when off) + live ping
          // to the Fortnite EU servers. Bolt only during a spike: muted = not caused by
          // this PC, orange = this PC is loading heavily right now.
          Rectangle {
            height: 24
            width: spikeContent.width + 14
            radius: 12
            color: root.theme.bgSurface

            Accessible.role: Accessible.Button
            Accessible.name: (TrafficShaping.active ? "Traffic shaping on" : "Traffic shaping off")
              + (TrafficShaping.locked ? ", locked by brother " + TrafficShaping.lockWindow : "")
              + (SpikeStatus.running ? ", ping " + SpikeStatus.ping + " ms" : "")
              + (SpikeStatus.byMe ? ", spike caused by this PC" : SpikeStatus.spike ? ", spike, not caused by this PC" : "")

            Row {
              id: spikeContent
              anchors.centerIn: parent
              spacing: 5

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\uF0E4"
                color: TrafficShaping.active ? root.theme.textPrimary : root.theme.textMuted
                font.pixelSize: 13
                font.family: root.iconFont
              }

              // lock: brother has booked the limiter right now (Discord bot)
              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: TrafficShaping.locked
                text: "\uF023"
                color: root.theme.textMuted
                font.pixelSize: 10
                font.family: root.iconFont
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: SpikeStatus.running
                text: SpikeStatus.ping + "ms"
                color: root.theme.textSecondary
                font.pixelSize: 11
                font.family: root.font
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: SpikeStatus.spike
                text: "\uF0E7"
                color: SpikeStatus.byMe ? root.theme.accentOrange : root.theme.textMuted
                font.pixelSize: 12
                font.family: root.iconFont
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: TrafficShaping.click()
            }
          }

          // Bluetooth
          Rectangle {
            height: 24
            width: btContent.width + 12
            radius: 12
            color: root.theme.bgSurface

            Accessible.role: Accessible.Button
            Accessible.name: {
              const adapter = Bluetooth.defaultAdapter;
              if (adapter && adapter.enabled && root.btConnected > 0) return "Bluetooth, " + root.btConnected + " devices connected";
              if (adapter && adapter.enabled) return "Bluetooth, no devices connected";
              return "Bluetooth off";
            }

            Row {
              id: btContent
              anchors.centerIn: parent
              spacing: 6

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                  const adapter = Bluetooth.defaultAdapter;
                  if (!adapter || !adapter.enabled) return "\uF294";
                  return "\uF293";
                }
                color: {
                  const adapter = Bluetooth.defaultAdapter;
                  if (!adapter || !adapter.enabled) return root.theme.textMuted;
                  return root.btConnected > 0 ? root.theme.accentGreen : root.theme.accentPrimary;
                }
                font.pixelSize: 14
                font.family: root.iconFont
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.btConnected > 0 ? root.btConnected : ""
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
                visible: root.btConnected > 0
              }
            }

            Process {
              id: btToggleProc
              command: ["qs", "ipc", "call", "bluetooth", "toggle"]
              running: false
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: btToggleProc.running = true
            }
          }

          // System Tray
          // There's an issue that some tray not display correctly.
          // https://github.com/quickshell-mirror/quickshell/issues/26
          // https://github.com/quickshell-mirror/quickshell/pull/777
          Rectangle {
            implicitHeight: 24
            implicitWidth: trayIcons.implicitWidth + 4
            radius: 12
            color: root.theme.bgSurface
            visible: SystemTray.items.count > 0

            RowLayout {
              id: trayIcons
              anchors.centerIn: parent
              spacing: 2

              Repeater {
                model: SystemTray.items

                MouseArea {
                  id: trayDelegate
                  required property SystemTrayItem modelData

                  Accessible.role: Accessible.Button
                  Accessible.name: modelData.tooltipTitle || modelData.title || "System tray item"

                  Layout.preferredWidth: 24
                  Layout.preferredHeight: 24

                  acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                  onClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                      modelData.activate()
                    } else if (mouse.button === Qt.RightButton) {
                      if (modelData.hasMenu) {
                        menuAnchor.open()
                      }
                    } else if (mouse.button === Qt.MiddleButton) {
                      modelData.secondaryActivate()
                    }
                  }

                  IconImage {
                    anchors.centerIn: parent
                    source: trayDelegate.modelData.icon
                    implicitSize: 16
                  }

                  QsMenuAnchor {
                    id: menuAnchor
                    menu: trayDelegate.modelData.menu

                    anchor.window: trayDelegate.QsWindow.window
                    anchor.adjustment: PopupAdjustment.Flip
                    anchor.onAnchoring: {
                      const window = trayDelegate.QsWindow.window;
                      const widgetRect = window.contentItem.mapFromItem(
                        trayDelegate, 0, trayDelegate.height,
                        trayDelegate.width, trayDelegate.height);
                      menuAnchor.anchor.rect = widgetRect;
                    }
                  }
                }
              }
            }
          }
        }
      }

    }
  }
}
