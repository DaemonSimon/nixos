import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "Hack Nerd Font"
  property string iconFont: "Symbols Nerd Font"

  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool powered: root.adapter ? root.adapter.enabled : false
  readonly property bool scanning: root.adapter ? root.adapter.discovering : false
  readonly property var devices: Bluetooth.devices
  readonly property int connectedCount: {
    var n = 0;
    for (const d of root.devices.values) if (d.connected) n++;
    return n;
  }

  IpcHandler {
    target: "bluetooth"

    function toggle(): void {
      btPanel.visible = !btPanel.visible
      if (btPanel.visible) {
        root.searchText = "";
        searchInput.forceActiveFocus();
      }
    }
  }

  property string searchText: ""

  function isHearing(d) { return ((d.name || "").toLowerCase().indexOf("unitron") >= 0); }

  // Hearing aids first, then connected, paired, rest; alphabetical within group.
  // Reading d.connected/d.paired inside the binding re-sorts on state changes.
  readonly property var filteredDevices: {
    const q = root.searchText.trim().toLowerCase();
    const arr = [];
    for (const d of root.devices.values) {
      const nm = d.name || d.address || "";
      if (q !== "" && !nm.toLowerCase().includes(q)) continue;
      const rank = root.isHearing(d) ? 0 : (d.connected ? 1 : ((d.paired || d.bonded) ? 2 : 3));
      arr.push({ dev: d, rank: rank, nm: nm.toLowerCase() });
    }
    arr.sort((x, y) => x.rank !== y.rank ? x.rank - y.rank : x.nm.localeCompare(y.nm));
    return arr.map(e => e.dev);
  }

  function setPower(on) {
    if (root.adapter) root.adapter.enabled = on;
  }

  function toggleScan() {
    if (root.adapter) root.adapter.discovering = !root.adapter.discovering;
  }

  PanelWindow {
    id: btPanel
    visible: false
    focusable: true
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-bluetooth"

    exclusionMode: ExclusionMode.Ignore

    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }

    // Dark overlay backdrop
    MouseArea {
      anchors.fill: parent
      onClicked: btPanel.visible = false

      Rectangle {
        anchors.fill: parent
        color: root.theme.bgOverlay
      }
    }

    // Bluetooth box
    Rectangle {
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.rightMargin: 12
      anchors.topMargin: 44
      width: 380
      height: 520
      radius: 20
      color: root.theme.bgBase
      border.color: root.theme.bgBorder
      border.width: 1

      MouseArea {
        anchors.fill: parent
        onClicked: event => event.accepted = true
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Header
        RowLayout {
          Layout.fillWidth: true
          spacing: 10

          Rectangle {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            radius: 18
            color: root.powered ? root.theme.bgSelected : root.theme.bgSurface
            Text {
              anchors.centerIn: parent
              text: root.powered ? "\uF293" : "\uF294"
              color: root.powered ? root.theme.accentPrimary : root.theme.textMuted
              font.pixelSize: 16
              font.family: root.iconFont
            }
          }

          Column {
            Layout.fillWidth: true
            spacing: 1
            Text {
              text: "Bluetooth"
              color: root.theme.textPrimary
              font.pixelSize: 15
              font.family: root.font
              font.bold: true
            }
            Text {
              text: !root.powered ? "Ausgeschaltet" : (root.scanning ? "Suche läuft…" : (root.connectedCount > 0 ? root.connectedCount + " verbunden" : "Nicht verbunden"))
              color: root.powered && root.connectedCount > 0 ? root.theme.accentGreen : root.theme.textMuted
              font.pixelSize: 11
              font.family: root.font
            }
          }

          // Scan button
          Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: 16
            opacity: root.powered ? 1 : 0.4
            color: root.scanning ? root.theme.bgSelected : (scanHover.containsMouse ? root.theme.bgHover : root.theme.bgSurface)
            Accessible.role: Accessible.Button
            Accessible.name: root.scanning ? "Suche stoppen" : "Suche starten"

            Text {
              anchors.centerIn: parent
              text: root.scanning ? "\uF1F8" : "\uF021"
              color: root.scanning ? root.theme.accentCyan : root.theme.textSecondary
              font.pixelSize: 13
              font.family: root.iconFont
            }

            MouseArea {
              id: scanHover
              anchors.fill: parent
              hoverEnabled: true
              enabled: root.powered
              cursorShape: Qt.PointingHandCursor
              onClicked: root.toggleScan()
            }
          }

          // Power toggle
          Rectangle {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 24
            radius: 12
            color: root.powered ? root.theme.accentPrimary : root.theme.bgSurface
            border.color: root.theme.bgBorder
            border.width: root.powered ? 0 : 1
            Accessible.role: Accessible.Button
            Accessible.name: root.powered ? "Bluetooth ausschalten" : "Bluetooth einschalten"

            Behavior on color { ColorAnimation { duration: 150 } }

            Rectangle {
              width: 18
              height: 18
              radius: 9
              color: root.theme.bgBase
              anchors.verticalCenter: parent.verticalCenter
              x: root.powered ? parent.width - width - 3 : 3
              Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: root.setPower(!root.powered)
            }
          }
        }

        // Search bar
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 36
          radius: 18
          color: root.theme.bgSurface
          border.color: searchInput.activeFocus ? root.theme.accentPrimary : root.theme.bgBorder
          border.width: 1

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 8

            Text {
              text: "\uF349"
              color: root.theme.textMuted
              font.pixelSize: 13
              font.family: root.iconFont
              Layout.alignment: Qt.AlignVCenter
            }

            TextInput {
              id: searchInput
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              color: root.theme.textPrimary
              font.pixelSize: 13
              font.family: root.font
              clip: true
              selectByMouse: true
              Accessible.role: Accessible.EditableText
              Accessible.name: "Geräte suchen"
              onTextChanged: root.searchText = text

              Keys.onEscapePressed: btPanel.visible = false

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Geräte filtern…"
                color: root.theme.textMuted
                font.pixelSize: 13
                font.family: root.font
                visible: searchInput.text === ""
              }
            }
          }
        }

        // Device list
        ListView {
          id: deviceList
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: 6
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          model: root.filteredDevices

          delegate: Rectangle {
            id: del
            required property var modelData

            readonly property bool paired: modelData.paired || modelData.bonded
            readonly property bool busy: modelData.pairing
            readonly property bool hearing: root.isHearing(modelData)
            readonly property bool conn: modelData.connected

            width: deviceList.width
            height: 56
            radius: 14
            color: cardHover.containsMouse ? root.theme.bgSelected : root.theme.bgSurface
            border.color: del.hearing ? root.theme.accentCyan : (del.conn ? root.theme.accentPrimary : "transparent")
            border.width: (del.hearing || del.conn) ? 1 : 0

            Behavior on color { ColorAnimation { duration: 120 } }

            // Click: connect / disconnect; right click: forget
            MouseArea {
              id: cardHover
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                  modelData.forget();
                } else if (!del.busy) {
                  if (del.conn) modelData.disconnect();
                  else modelData.connect();
                }
              }
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 12
              anchors.rightMargin: 14
              spacing: 12

              Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 17
                color: del.conn ? root.theme.bgSelected : root.theme.bgBase

                Text {
                  anchors.centerIn: parent
                  text: del.hearing ? "\uDB81\uDFC0" : (del.conn ? "\uF293" : "\uF294")
                  color: del.hearing ? root.theme.accentCyan : (del.conn ? root.theme.accentPrimary : root.theme.textMuted)
                  font.pixelSize: 16
                  font.family: root.iconFont
                }
              }

              Column {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                Text {
                  text: modelData.name || modelData.address || "Unbekanntes Gerät"
                  color: root.theme.textPrimary
                  font.pixelSize: 13
                  font.family: root.font
                  font.bold: del.hearing
                  elide: Text.ElideRight
                  width: parent.width
                }

                Text {
                  text: {
                    if (del.busy) return "Koppeln…";
                    if (del.conn) return "Verbunden";
                    if (del.paired) return "Gekoppelt";
                    return "Verfügbar";
                  }
                  color: {
                    if (del.conn) return root.theme.accentGreen;
                    if (del.busy) return root.theme.accentOrange;
                    if (del.paired) return root.theme.accentCyan;
                    return root.theme.textMuted;
                  }
                  font.pixelSize: 10
                  font.family: root.font
                }
              }

              // Battery (value may be 0..1 or 0..100)
              Text {
                readonly property real pct: modelData.battery <= 1 ? modelData.battery * 100 : modelData.battery
                visible: modelData.batteryAvailable
                text: "\uF240 " + Math.round(pct) + "%"
                color: pct < 15 ? root.theme.batteryCritical : (pct < 30 ? root.theme.batteryWarning : root.theme.textSecondary)
                font.pixelSize: 11
                font.family: root.iconFont
              }

              // Hover action hint
              Text {
                visible: cardHover.containsMouse && !del.busy
                text: del.conn ? "Trennen" : "Verbinden"
                color: del.conn ? root.theme.accentRed : root.theme.accentPrimary
                font.pixelSize: 11
                font.family: root.font
                font.bold: true
              }
            }
          }

          // Empty state
          Text {
            anchors.centerIn: parent
            text: root.powered ? (root.scanning ? "Suche nach Geräten…" : "Keine Geräte gefunden\nStarte die Suche oben") : "Bluetooth ist aus"
            color: root.theme.textMuted
            font.pixelSize: 12
            font.family: root.font
            horizontalAlignment: Text.AlignHCenter
            visible: deviceList.count === 0
          }
        }

        // Footer hint
        Text {
          Layout.fillWidth: true
          text: "Klick: verbinden / trennen  ·  Rechtsklick: entfernen"
          color: root.theme.textMuted
          font.pixelSize: 10
          font.family: root.font
          horizontalAlignment: Text.AlignHCenter
        }
      }
    }
  }
}
