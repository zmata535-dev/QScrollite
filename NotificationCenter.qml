import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property var service

    screen: Quickshell.screens[0]
    implicitWidth: screen.width
    implicitHeight: screen.height
    visible: service.notificationCenterOpen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: service.switcherService && service.switcherService.raisedCardModule === "notifications"
        ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-notification-center"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    readonly property real targetRightMargin: 16
    property real cardRightMargin: targetRightMargin
    property bool closing: false

    function offscreenMargin() {
        return -(card.width > 0 ? card.width + 32 : 460)
    }

    function openFromRight() {
        if (!root.visible || closing) return
        slideOut.stop()
        var offscreen = offscreenMargin()
        cardRightMargin = offscreen
        slideIn.from = offscreen
        slideIn.to = targetRightMargin
        slideIn.restart()
    }

    function closeWithSlide() {
        if (closing) return
        closing = true
        slideIn.stop()
        var offscreen = offscreenMargin()
        slideOut.from = cardRightMargin
        slideOut.to = offscreen
        slideOut.restart()
    }

    onVisibleChanged: {
        if (visible) {
            closing = false
            if (service.switcherService)
                service.switcherService.raiseCardModule("notifications")
            openFromRight()
        } else {
            closing = false
            slideIn.stop()
            slideOut.stop()
            cardRightMargin = targetRightMargin
        }
    }

    onWidthChanged: {
        if (visible && root.width > 0 && !closing && !slideIn.running && cardRightMargin !== targetRightMargin) {
            cardRightMargin = targetRightMargin
        }
    }

    Component.onCompleted: {
        if (visible) {
            if (service.switcherService)
                service.switcherService.raiseCardModule("notifications")
            openFromRight()
        }
    }

    NumberAnimation {
        id: slideIn
        target: root
        property: "cardRightMargin"
        duration: 280
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: slideOut
        target: root
        property: "cardRightMargin"
        duration: 220
        easing.type: Easing.InCubic
        onFinished: {
            root.closing = false
            root.cardRightMargin = root.targetRightMargin
            root.service.closeCenter()
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.closeWithSlide()

        Rectangle {
            anchors.fill: parent
            color: "#35080c16"
            MouseArea {
                anchors.fill: parent
                onClicked: root.closeWithSlide()
            }
        }

        GlowBorder { targetItem: card; cornerRadius: card.radius }

        Rectangle {
            id: card
            width: Math.min(315, root.width > 64 ? root.width - 32 : 315)
            height: Math.min(680, root.height > 64 ? root.height - 32 : 680)
            anchors.right: parent.right
            anchors.rightMargin: root.cardRightMargin
            anchors.verticalCenter: parent.verticalCenter
            radius: 14
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1

            MouseArea { anchors.fill: parent; onClicked: {} }

            CardCloseButton {
                onClicked: root.closeWithSlide()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    Layout.rightMargin: 24
                    Text {
                        Layout.fillWidth: true
                        text: "Notifications"
                        color: "#e2e8f0"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 15
                    }

                    Rectangle {
                        visible: root.service.unread.length > 0
                        implicitWidth: clearLabel.implicitWidth + 14
                        implicitHeight: 24
                        radius: 6
                        color: clearMouse.containsMouse ? "#3b1e28" : "#161d2a"
                        border.color: clearMouse.containsMouse ? "#ff6b81" : "#2b364a"
                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: "Clear all"
                            color: clearMouse.containsMouse ? "#ffb3ba" : "#8092ab"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                        }
                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.service.dismissAllUnread()
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#283448" }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Text {
                        anchors.centerIn: parent
                        visible: root.service.unread.length === 0
                        text: "No unread notifications"
                        color: "#8092ab"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                    }

                    ListView {
                        anchors.fill: parent
                        spacing: 8
                        clip: true
                        model: root.service.unread
                        delegate: NotificationCard {
                            required property var modelData
                            itemData: modelData
                            service: root.service
                            width: ListView.view.width
                            height: 92
                            radius: 9
                        }
                    }
                }
            }
        }
    }
}
