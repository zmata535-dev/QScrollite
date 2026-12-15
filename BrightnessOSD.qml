import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShellOSD {
    id: root
    required property var service

    visible: service.brightnessOsdVisible
    layerNamespace: "qscrollite-brightness-osd"
    cardWidth: 260
    cardHeight: 46
    headerPixelSize: 10
    valuePixelSize: 9
    verticalPadding: 4
    contentSpacing: 1
    labelText: "󰛨"
    valueText: service.brightnessPercent + "%"

    Slider {
        id: brightnessSlider
        Layout.fillWidth: true
        implicitHeight: 18
        from: 1
        to: 100
        stepSize: 1
        onMoved: root.service.setBrightness(value)

        Binding {
            target: brightnessSlider
            property: "value"
            value: root.service.brightnessPercent
            when: !brightnessSlider.pressed
        }

        background: Rectangle {
            x: brightnessSlider.leftPadding
            y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
            width: brightnessSlider.availableWidth
            height: 4
            radius: 2
            color: "#252f40"
            Rectangle {
                width: brightnessSlider.visualPosition * parent.width
                height: parent.height
                radius: parent.radius
                color: "#e5d887"
            }
        }

        handle: Rectangle {
            x: brightnessSlider.leftPadding + brightnessSlider.visualPosition * (brightnessSlider.availableWidth - width)
            y: brightnessSlider.topPadding + brightnessSlider.availableHeight / 2 - height / 2
            width: 13
            height: 13
            radius: 7
            color: "#f0dd89"
            border.color: "#fff0b3"
            border.width: 1
        }
    }
}
