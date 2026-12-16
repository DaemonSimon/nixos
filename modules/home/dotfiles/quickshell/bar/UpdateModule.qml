import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick
import QtQuick.Layouts

// Update popup (opened from the bar button), password prompt via polkit
// agent and a separate live-log window. Closing either never stops the update.
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "Hack Nerd Font"

  PolkitAgent { id: agent }
  readonly property var flow: agent.flow

  // password prompt appears inside the popup, so make sure it is open
  Connections {
    target: agent
    function onAuthenticationRequestStarted() { UpdateCheck.popupOpen = true; pw.text = ""; pw.forceActiveFocus(); }
  }

  PanelWindow {
    id: panel
    visible: UpdateCheck.popupOpen
    focusable: true
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "quickshell-update"
    exclusionMode: ExclusionMode.Ignore

    anchors { top: true; bottom: true; left: true; right: true }

    MouseArea {
      anchors.fill: parent
      onClicked: UpdateCheck.popupOpen = false
      Rectangle { anchors.fill: parent; color: root.theme.bgOverlay }
    }

    Rectangle {
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.rightMargin: 12
      anchors.topMargin: 44
      width: 440
      height: col.implicitHeight + 32
      radius: 12
      color: root.theme.bgBase
      border.color: root.theme.bgBorder
      border.width: 1

      // swallow clicks inside the box
      MouseArea { anchors.fill: parent }

      Keys.onEscapePressed: UpdateCheck.popupOpen = false

      ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 10

        Text {
          text: "󰚰 System-Update"
          color: root.theme.textPrimary
          font.pixelSize: 14
          font.bold: true
          font.family: root.font
        }

        Text {
          Layout.fillWidth: true
          wrapMode: Text.Wrap
          font.pixelSize: 12
          font.family: root.font
          color: UpdateCheck.failed ? root.theme.accentRed : root.theme.textSecondary
          text: UpdateCheck.running ? "Läuft … Schritt " + UpdateCheck.step + "/7"
              : UpdateCheck.failed ? "Fehlgeschlagen"
              : UpdateCheck.finished ? "Fertig" + (UpdateCheck.reboot ? " – Neustart nötig" : "")
              : UpdateCheck.updateDue ? "Letztes Update vor " + UpdateCheck.days + " Tagen"
              : UpdateCheck.reboot ? "Neustart nötig" : "System ist aktuell"
        }

        // preview: biggest upcoming changes
        RowLayout {
          visible: !UpdateCheck.running && (UpdateCheck.updateDue || UpdateCheck.previewTotal > 0)
          Layout.fillWidth: true
          Text {
            Layout.fillWidth: true
            text: UpdateCheck.previewRunning ? "Wird berechnet…" : "Größte Änderungen"
            color: root.theme.textMuted
            font.pixelSize: 11
            font.family: root.font
          }
          Text {
            text: "󰑓"
            color: UpdateCheck.previewRunning ? root.theme.textMuted : root.theme.accentPrimary
            font.pixelSize: 14
            font.family: root.font
            MouseArea {
              anchors.fill: parent
              anchors.margins: -4
              enabled: !UpdateCheck.previewRunning
              cursorShape: Qt.PointingHandCursor
              onClicked: UpdateCheck.refreshPreview()
            }
          }
        }
        Repeater {
          model: UpdateCheck.running ? [] : UpdateCheck.previewChanges.slice(0, 8)
          delegate: Text {
            required property var modelData
            Layout.fillWidth: true
            elide: Text.ElideRight
            color: root.theme.textSecondary
            font.pixelSize: 11
            font.family: root.font
            text: {
              const n = modelData.name.charAt(0).toUpperCase() + modelData.name.slice(1);
              const v = modelData.old === null ? "neu " + modelData.new
                      : modelData.new === null ? modelData.old + " (entfernt)"
                      : modelData.old + " → " + modelData.new;
              const s = modelData.size === null || modelData.size === undefined ? ""
                      : "  ·  " + (modelData.size >= 1048576 ? Math.round(modelData.size / 1048576) + " MB" : Math.max(1, Math.round(modelData.size / 1024)) + " KB");
              return n + " " + v + s;
            }
          }
        }
        Text {
          visible: !UpdateCheck.running && UpdateCheck.previewTotal > 8
          text: "und " + (UpdateCheck.previewTotal - 8) + " weitere"
          color: root.theme.textMuted
          font.pixelSize: 11
          font.family: root.font
        }

        // progress bar (shown while running or after a run)
        Rectangle {
          visible: UpdateCheck.running || UpdateCheck.finished || UpdateCheck.failed
          Layout.fillWidth: true
          height: 10
          radius: 5
          color: root.theme.bgSurface
          Rectangle {
            width: parent.width * UpdateCheck.percent / 100
            height: parent.height
            radius: 5
            color: UpdateCheck.failed ? root.theme.accentRed : (UpdateCheck.finished ? root.theme.accentGreen : root.theme.accentPrimary)
            Behavior on width { NumberAnimation { duration: 300 } }
          }
        }
        Text {
          visible: UpdateCheck.running
          text: "ca. " + UpdateCheck.percent + " % (Schätzung)"
          color: root.theme.textMuted
          font.pixelSize: 11
          font.family: root.font
        }

        // summary after run
        Text {
          visible: !UpdateCheck.running && UpdateCheck.summaryLines.length > 0
          Layout.fillWidth: true
          wrapMode: Text.Wrap
          text: UpdateCheck.summaryLines.join("\n")
          color: root.theme.textSecondary
          font.pixelSize: 11
          font.family: "monospace"
        }

        // polkit password prompt
        ColumnLayout {
          visible: root.flow !== null && root.flow !== undefined && !root.flow.isCompleted
          Layout.fillWidth: true
          spacing: 6

          Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.flow ? root.flow.message : ""
            color: root.theme.textPrimary
            font.pixelSize: 12
            font.family: root.font
          }
          Text {
            visible: root.flow && root.flow.supplementaryMessage !== ""
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.flow ? root.flow.supplementaryMessage : ""
            color: root.flow && root.flow.supplementaryIsError ? root.theme.accentRed : root.theme.textMuted
            font.pixelSize: 11
            font.family: root.font
          }
          Text {
            visible: root.flow && root.flow.failed
            text: "Falsches Passwort"
            color: root.theme.accentRed
            font.pixelSize: 11
            font.family: root.font
          }
          Rectangle {
            visible: root.flow && root.flow.isResponseRequired
            Layout.fillWidth: true
            height: 30
            radius: 6
            color: root.theme.bgSurface
            border.color: root.theme.accentPrimary
            border.width: 1
            TextInput {
              id: pw
              anchors.fill: parent
              anchors.margins: 6
              verticalAlignment: TextInput.AlignVCenter
              echoMode: root.flow && root.flow.responseVisible ? TextInput.Normal : TextInput.Password
              color: root.theme.textPrimary
              font.pixelSize: 12
              font.family: root.font
              focus: true
              onAccepted: if (root.flow) { root.flow.submit(text); text = ""; }
            }
          }
          RowLayout {
            spacing: 8
            Rectangle {
              Layout.preferredHeight: 28
              Layout.preferredWidth: 90
              radius: 8
              color: root.theme.accentPrimary
              Text { anchors.centerIn: parent; text: "OK"; color: root.theme.bgBase; font.bold: true; font.pixelSize: 12; font.family: root.font }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.flow) { root.flow.submit(pw.text); pw.text = ""; }
              }
            }
            Rectangle {
              Layout.preferredHeight: 28
              Layout.preferredWidth: 90
              radius: 8
              color: root.theme.bgSurface
              Text { anchors.centerIn: parent; text: "Abbrechen"; color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.flow) root.flow.cancelAuthenticationRequest()
              }
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          Rectangle {
            visible: !UpdateCheck.running
            Layout.preferredHeight: 28
            Layout.fillWidth: true
            radius: 8
            color: root.theme.accentPrimary
            Text {
              anchors.centerIn: parent
              text: UpdateCheck.failed ? "Erneut versuchen" : "Update starten"
              color: root.theme.bgBase
              font.bold: true
              font.pixelSize: 12
              font.family: root.font
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: UpdateCheck.runUpdate()
            }
          }
          Rectangle {
            Layout.preferredHeight: 28
            Layout.fillWidth: true
            radius: 8
            color: root.theme.bgSurface
            Text { anchors.centerIn: parent; text: "Details"; color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: UpdateCheck.logOpen = true
            }
          }
        }
      }
    }
  }

  FloatingWindow {
    id: logWin
    visible: UpdateCheck.logOpen
    title: "System-Update – Log"
    implicitWidth: 760
    implicitHeight: 480
    color: root.theme.bgBase
    onVisibleChanged: if (!visible) UpdateCheck.logOpen = false

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 10
      spacing: 8

      Flickable {
        id: flick
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: width
        contentHeight: logTxt.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        property bool follow: true
        onContentHeightChanged: if (follow) contentY = Math.max(0, contentHeight - height)
        onMovementEnded: follow = contentY >= contentHeight - height - 4

        Text {
          id: logTxt
          width: flick.width
          wrapMode: Text.WrapAnywhere
          text: UpdateCheck.logText === "" ? "(noch keine Ausgabe)" : UpdateCheck.logText
          color: root.theme.textSecondary
          font.pixelSize: 12
          font.family: "monospace"
        }
      }

      Rectangle {
        Layout.alignment: Qt.AlignRight
        Layout.preferredHeight: 28
        Layout.preferredWidth: 100
        radius: 8
        color: root.theme.bgSurface
        Text { anchors.centerIn: parent; text: "Schließen"; color: root.theme.textPrimary; font.pixelSize: 12; font.family: root.font }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: UpdateCheck.logOpen = false
        }
      }
    }
  }
}
