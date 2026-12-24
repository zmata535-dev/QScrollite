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

    Timer {
        id: revealAfterExit
        interval: 280
        repeat: false
        onTriggered: {
            if (edge.service.dismissedManually && !edge.service.open && !edge.service.closing)
                edge.service.showFromEdge()
        }
    }

    MouseArea {
        id: triggerArea
        width: parent.width * 0.20
        height: parent.height
        anchors.horizontalCenter: parent.horizontalCenter
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        onEntered: edge.service.toggleFromEdge()
        onExited: {
            if (edge.service.dismissedManually)
                revealAfterExit.restart()
        }
        onPressed: function(mouse) {
            edge.service.close()
            edge.service.dismissedManually = false
            revealAfterExit.stop()
            edge.service.openCalendar()
        }
    }
}
