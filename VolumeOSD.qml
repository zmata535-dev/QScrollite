import QtQuick
import QtQuick.Layouts

ShellOSD {
    id: root
    required property var service

    visible: service.volumeOsdVisible
    layerNamespace: "qscrollite-volume-osd"
    cardWidth: 208
    cardHeight: 54
    labelText: service.volumeMuted ? "󰝟  Muted" : "󰕾  Volume"
    valueText: service.volumeMuted ? "" : service.volumePercent + "%"

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 5
        radius: 3
        color: "#252f40"

        Rectangle {
            width: parent.width * (root.service.volumeMuted ? 0 : root.service.volumePercent / 100)
            height: parent.height
            radius: parent.radius
            color: root.service.volumeMuted ? "#8092ab" : "#8fd8cf"
        }
    }
}
