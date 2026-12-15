import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property var service

    screen: Quickshell.screens[0]
    visible: service.toasts.length > 0
    implicitWidth: 380
    implicitHeight: Math.min(service.toasts.length, 5) * 96 + Math.max(0, Math.min(service.toasts.length, 5) - 1) * 8 + 20
    color: "transparent"
    anchors { top: true; right: true }
    margins { top: 16; right: 16 }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-notifications"
    exclusionMode: ExclusionMode.Ignore

    Column {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 8

        Repeater {
            model: root.service.toasts.slice(0, 5)
            delegate: NotificationCard {
                required property var modelData
                itemData: modelData
                service: root.service
                width: root.width - 8
                height: 96
                radius: 14
                showGlow: false
                showTooltip: true
                cardPadding: 11
                iconSize: 30
                titleSize: 12
                bodySize: 11
                dismissGlyph: "×"
                dismissPixelSize: 17
                dismissAlignTop: true

                Timer {
                    interval: Math.max(1, root.service.timeoutSeconds) * 1000
                    running: true
                    repeat: false
                    onTriggered: root.service.removeToast(modelData.id)
                }
            }
        }
    }
}
