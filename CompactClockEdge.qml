import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: edge

    required property var modelData
    required property var service

    screen: modelData
    color: "transparent"

    anchors {
        left: true
        right: true
        top: true
    }

    implicitHeight: 1

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-compact-clock-hotcorner"
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: triggerArea }

    MouseArea {
        id: triggerArea
        width: parent.width * 0.20
        height: parent.height
        anchors.horizontalCenter: parent.horizontalCenter
        acceptedButtons: edge.service.open
            ? Qt.LeftButton | Qt.RightButton
            : Qt.NoButton
        hoverEnabled: true
        onEntered: edge.service.toggleFromEdge()
        onPressed: function(mouse) {
            edge.service.close()
            if (mouse.button === Qt.LeftButton)
                edge.service.openCalendar()
        }
    }
}
