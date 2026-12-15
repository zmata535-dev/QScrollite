import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    property string layerNamespace: "qscrollite-osd"
    property string labelText: ""
    property string valueText: ""
    property int cardWidth: 224
    property int cardHeight: 52
    property int headerPixelSize: 11
    property int valuePixelSize: 10
    property int verticalPadding: 8
    property int contentSpacing: 4
    default property alias content: bodyLayout.data

    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    implicitWidth: cardWidth + 16
    implicitHeight: cardHeight + 16
    color: "transparent"
    anchors { bottom: true }
    margins { bottom: 64 }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: layerNamespace
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    GlowBorder { targetItem: card; cornerRadius: card.radius }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: root.cardWidth
        height: root.cardHeight
        radius: 12
        color: "#eb111722"
        border.color: "#3b4a63"
        border.width: 1

        ColumnLayout {
            id: bodyLayout
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: root.verticalPadding
            anchors.bottomMargin: root.verticalPadding
            spacing: root.contentSpacing

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.labelText
                    color: "#c0c0d8"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: root.headerPixelSize
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.valueText
                    color: "#c0c0d8"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: root.valuePixelSize
                }
            }
        }
    }
}
