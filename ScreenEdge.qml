import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: edge

    required property var modelData
    required property string side
    property real coverage: 0.20
    property string layerNamespace: "quickshell-hot-edge-" + side
    readonly property bool hovered: triggerArea.containsMouse
    signal triggered()
    signal clicked()

    readonly property bool isHorizontal: side === "top" || side === "bottom"

    screen: modelData
    color: "transparent"
    implicitWidth: isHorizontal ? (modelData ? modelData.width : 1) : 1
    implicitHeight: isHorizontal ? 1 : (modelData ? modelData.height : 1)

    anchors {
        top: side === "top" || !isHorizontal
        bottom: side === "bottom" || !isHorizontal
        left: side === "left" || isHorizontal
        right: side === "right" || isHorizontal
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: layerNamespace
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: triggerArea }

    MouseArea {
        id: triggerArea
        anchors.centerIn: parent
        width: edge.isHorizontal ? parent.width * edge.coverage : parent.width
        height: edge.isHorizontal ? parent.height : parent.height * edge.coverage
        hoverEnabled: true
        acceptedButtons: (edge.side === "left" || edge.side === "right") ? Qt.AllButtons : Qt.NoButton
        onEntered: edge.triggered()
        onClicked: edge.clicked()
    }
}
