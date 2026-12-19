import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

// Small confirm popup when the limiter switch is clicked while the brother has
// booked it (TrafficShaping.locked). Override -> limiter-override, brother gets a DM.
Scope {
  id: root
  property var theme: DefaultTheme {}
  property string font: "Hack Nerd Font"

  PanelWindow {
    visible: TrafficShaping.popupOpen
    focusable: true
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "quickshell-limiter"
    exclusionMode: ExclusionMode.Ignore

    anchors { top: true; bottom: true; left: true; right: true }

    // click outside closes
    MouseArea {
      anchors.fill: parent
      onClicked: TrafficShaping.popupOpen = false
    }

    Rectangle {
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.rightMargin: 12
      anchors.topMargin: 44
      width: 300
      height: col.implicitHeight + 28
      radius: 12
      color: root.theme.bgBase
      border.color: root.theme.bgBorder
      border.width: 1

      focus: true
      Keys.onEscapePressed: TrafficShaping.popupOpen = false

      MouseArea { anchors.fill: parent } // swallow clicks inside the box

      ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 8

        Text {
          text: "Limiter gesperrt"
          color: root.theme.textPrimary
          font.pixelSize: 13
          font.bold: true
          font.family: root.font
        }

        Text {
          Layout.fillWidth: true
          wrapMode: Text.Wrap
          text: "Dein Bruder hat den Limiter von " + TrafficShaping.lockWindow.replace("-", " bis ") + " Uhr eingeschaltet."
          color: root.theme.textSecondary
          font.pixelSize: 11
          font.family: root.font
        }

        Text {
          Layout.fillWidth: true
          wrapMode: Text.Wrap
          text: "Wenn du ihn ausschaltest, bekommt er eine Nachricht."
          color: root.theme.textMuted
          font.pixelSize: 11
          font.family: root.font
        }

        RowLayout {
          Layout.alignment: Qt.AlignRight
          Layout.topMargin: 4
          spacing: 6

          Repeater {
            model: [
              { label: "Abbrechen", action: () => TrafficShaping.popupOpen = false },
              { label: "Trotzdem ausschalten", action: () => TrafficShaping.override() }
            ]
            delegate: Rectangle {
              required property var modelData
              height: 24
              width: btnText.implicitWidth + 20
              radius: 12
              color: btnArea.containsMouse ? root.theme.bgBorder : root.theme.bgSurface

              Text {
                id: btnText
                anchors.centerIn: parent
                text: parent.modelData.label
                color: root.theme.textPrimary
                font.pixelSize: 11
                font.family: root.font
              }

              MouseArea {
                id: btnArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: parent.modelData.action()
              }
            }
          }
        }
      }
    }
  }
}
