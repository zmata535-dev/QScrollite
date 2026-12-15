import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property var service

    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    visible: controlVisible
    implicitWidth: 196
    implicitHeight: 42
    anchors { top: true; right: true }
    margins { top: 10; right: 12 }
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-qtextpicker-cancel"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property bool controlVisible: false

    Timer {
        id: controlTimer
        interval: 900
        repeat: false
        running: root.service.qTextPickerCapturing && !root.controlVisible
        onTriggered: root.controlVisible = true
    }

    Rectangle {
        id: cancelCard
        anchors.fill: parent
        radius: 9
        color: "#e6111722"
        border.color: "#68d7ff"
        border.width: 2

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Selecting text…"
                color: "#e2e8f0"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 10
            }

            ShellButton {
                Layout.preferredWidth: 68
                implicitHeight: 26
                danger: true
                font.pixelSize: 10
                enabled: !root.service.qTextPickerCancelRequested
                text: root.service.qTextPickerCancelRequested ? "Canceling…" : "Cancel"
                onClicked: root.service.cancelScreenTextCapture()
            }
        }
    }
}
