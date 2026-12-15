import QtQuick

Rectangle {
    id: root

    property real cornerRadius: parent && parent.radius !== undefined ? parent.radius : 14
    property string glyph: "✕"
    property int glyphSize: 11
    signal clicked()

    anchors.top: parent ? parent.top : undefined
    anchors.right: parent ? parent.right : undefined
    z: 20

    width: 30
    height: 28
    topLeftRadius: 0
    topRightRadius: cornerRadius
    bottomLeftRadius: 10
    bottomRightRadius: 0

    color: mouse.containsMouse ? "#42202c" : "#161d2a"
    border.width: 1
    border.color: mouse.containsMouse
        ? "#ff6b81"
        : (parent && parent.border ? parent.border.color : "#3b4a63")

    Text {
        anchors.centerIn: parent
        text: root.glyph
        color: mouse.containsMouse ? "#ffb3ba" : "#8092ab"
        font.family: "JetBrainsMono Nerd Font Mono"
        font.weight: Font.Light
        font.pixelSize: root.glyphSize
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
