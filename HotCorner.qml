import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: window

    required property var modelData
    required property var service
    required property string corner

    readonly property var cornerCfg: ({
        "top-left":     { top: true,  bottom: false, left: true,  right: false, ns: "tl" },
        "top-right":    { top: true,  bottom: false, left: false, right: true,  ns: "tr" },
        "bottom-left":  { top: false, bottom: true,  left: true,  right: false, ns: "bl" },
        "bottom-right": { top: false, bottom: true,  left: false, right: true,  ns: "br" }
    })[corner]
    readonly property string screenName: modelData ? modelData.name : ""

    function trigger(clickButton) {
        if (window.service) window.service.triggerCorner(window.corner, window.screenName, clickButton || false)
    }

    screen: modelData
    anchors {
        top: cornerCfg.top
        bottom: cornerCfg.bottom
        left: cornerCfg.left
        right: cornerCfg.right
    }

    implicitWidth: service ? service.cornerSize : 12
    implicitHeight: service ? service.cornerSize : 12

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-hotcorner-" + cornerCfg.ns
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    HotCornerIndicator {
        service: window.service
        corner: window.corner
        screenName: window.screenName
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
                window.trigger("left")
            } else if (mouse.button === Qt.RightButton) {
                window.trigger("right")
            }
        }
    }
}
