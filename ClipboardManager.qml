import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root

    required property var service
    required property var clipboardService

    screen: Quickshell.screens[0]
    visible: service.clipboardOpen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: service.raisedCardModule === "clipboard" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-clipboard-manager"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { Region { item: card } }
    property real cardX: -600
    property real openTargetX: 12
    property bool openingScheduled: false

    function positionOppositeFocusedWindow() {
        openTargetX = PanelPlacement.oppositeTargetX(service, root.screen.x,
            root.width, card.width, 12, "clipboard")
    }

    function openFromOppositeSide() {
        if (!visible || slideIn.running || openingScheduled) return
        openingScheduled = true
        Qt.callLater(function() {
            root.openingScheduled = false
            if (!root.visible || card.width <= 0 || root.width <= 0) return
            positionOppositeFocusedWindow()
            cardX = PanelPlacement.entryX(openTargetX, root.width, card.width, root.screen.x, 12)
            slideIn.to = openTargetX
            slideIn.restart()
        })
    }

    function repositionAfterSwitcher(ignoreSwitcher) {
        Qt.callLater(function() {
            if (!root.visible || (!ignoreSwitcher && PanelPlacement.switcherActive(root.service))) return
            root.positionOppositeFocusedWindow()
            slideIn.stop()
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    NumberAnimation {
        id: slideIn
        target: root
        property: "cardX"
        to: root.openTargetX
        duration: 300
        easing.type: Easing.OutCubic
    }

    Connections {
        target: root.service
        function onActiveWindowIdChanged() { root.repositionAfterSwitcher() }
        function onOpenChanged() { if (!root.service.open) root.repositionAfterSwitcher() }
        function onAppSwitcherHoveredChanged() {
            if (!root.service.appSwitcherHovered) root.repositionAfterSwitcher()
        }
        function onMoveCardsRightRequested() { root.repositionAfterSwitcher(true) }
        function onMoveCardsLeftRequested() { root.repositionAfterSwitcher(true) }
    }

    onVisibleChanged: {
        if (visible) {
            service.raiseCardModule("clipboard")
            openFromOppositeSide()
        } else {
            slideIn.stop()
        }
    }

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("clipboard", function() {
                return { visible: root.visible, width: card.width, x: root.cardX }
            })
        }
        if (visible) openFromOppositeSide()
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("clipboard")
    }

    onWidthChanged: {
        if (visible && !slideIn.running && cardX !== openTargetX)
            openFromOppositeSide()
    }

    function close() {
        service.clipboardOpen = false
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.close()
    }

    function previewText(value) {
        return String(value || "").replace(/\r\n/g, "\n").replace(/\n/g, "  ↵  ")
    }

    Item {
        anchors.fill: parent

        GlowBorder { targetItem: card; cornerRadius: card.radius }

        Rectangle {
            id: card
            width: Math.min(336, root.width - 32)
            height: Math.min(620, root.height - 64)
            x: root.cardX
            y: (parent.height - height) / 2
            radius: 14
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1

            MouseArea {
                anchors.fill: parent
                onPressed: root.service.raiseCardModule("clipboard")
            }

            CardCloseButton {
                onClicked: root.close()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Layout.rightMargin: 20
                    Text {
                        Layout.fillWidth: true
                        text: "Clipboard Manager"
                        color: "#e2e8f0"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 17
                    }
                    ShellButton {
                        id: screenCaptureButton
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        text: "󰆞"
                        font.pixelSize: 22
                        onClicked: root.service.openQTextPicker()
                        ShellToolTip {
                            parent: screenCaptureButton
                            visible: screenCaptureButton.hovered
                            text: "Screen Capture"
                        }
                    }
                    ShellButton {
                        id: colorPickerButton
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        text: "󰈋"
                        font.pixelSize: 22
                        onClicked: root.service.pickScreenColor()
                        ShellToolTip {
                            parent: colorPickerButton
                            visible: colorPickerButton.hovered
                            text: root.service.lastPickedColor
                                ? ("Color Picker · " + root.service.lastPickedColor)
                                : "Color Picker"
                        }
                    }
                    ShellButton {
                        id: clearHistoryButton
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        text: "󰃢"
                        font.pixelSize: 18
                        danger: true
                        enabled: root.clipboardService.clipboardHistory.length > 0
                        onClicked: root.clipboardService.clearClipboardHistory()
                        ShellToolTip {
                            parent: clearHistoryButton
                            visible: clearHistoryButton.hovered
                            text: "Clear history"
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Select an item to copy it again · text & image history saved locally"
                    color: "#8092ab"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }

                ListView {
                    id: historyList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.clipboardService.clipboardHistory
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: historyDelegate
                        required property string modelData
                        readonly property var imageInfo: root.clipboardService.parseClipboardImageItem(modelData)
                        readonly property bool isImage: !!imageInfo
                        width: historyList.width
                        height: isImage
                            ? Math.max(76, imagePreviewBox.implicitHeight + 16)
                            : Math.min(110, Math.max(48, contentText.implicitHeight + 12))
                        radius: 7
                        color: itemMouse.containsMouse ? "#202a3a" : "#161d2a"
                        border.color: itemMouse.containsMouse ? "#abc7ff" : "#2b364a"

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            anchors.rightMargin: historyDelegate.isImage ? 36 : 68
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.service.copyClipboardHistoryItem(historyDelegate.modelData)
                        }

                        ColumnLayout {
                            id: imagePreviewBox
                            visible: historyDelegate.isImage
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10
                            anchors.rightMargin: 40
                            spacing: 4

                            Image {
                                id: imageThumb
                                Layout.fillWidth: true
                                Layout.maximumHeight: 110
                                asynchronous: true
                                cache: true
                                fillMode: Image.PreserveAspectFit
                                horizontalAlignment: Image.AlignLeft
                                sourceSize: Qt.size(260, 110)
                                source: historyDelegate.isImage ? ("file://" + historyDelegate.imageInfo.path) : ""
                            }

                            Text {
                                Layout.fillWidth: true
                                text: historyDelegate.isImage
                                    ? ((imageThumb.implicitWidth > 0 && imageThumb.implicitHeight > 0
                                        ? (imageThumb.implicitWidth + "×" + imageThumb.implicitHeight + " · ")
                                        : "") + String(historyDelegate.imageInfo.mime || "image"))
                                    : ""
                                color: "#8092ab"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            id: contentText
                            visible: !historyDelegate.isImage
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 70
                            anchors.topMargin: 6
                            anchors.bottomMargin: 6
                            text: historyDelegate.isImage ? "" : root.previewText(historyDelegate.modelData)
                            color: "#dce5f2"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 11
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            wrapMode: Text.WrapAnywhere
                            verticalAlignment: Text.AlignVCenter
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            ShellButton {
                                id: moveToNoteButton
                                visible: !historyDelegate.isImage
                                width: 28
                                height: 24
                                text: "➜▤"
                                leftPadding: 1
                                rightPadding: 1
                                font.family: "DejaVu Sans"
                                font.pixelSize: 12
                                onClicked: root.service.moveClipboardHistoryItemToNote(historyDelegate.modelData)

                                ShellToolTip {
                                    parent: moveToNoteButton
                                    visible: moveToNoteButton.hovered
                                    text: "Move to Note"
                                }
                            }

                            ShellButton {
                                id: deleteItemButton
                                width: 24
                                height: 24
                                danger: true
                                text: "✕"
                                leftPadding: 1
                                rightPadding: 1
                                font.pixelSize: 10
                                onClicked: root.clipboardService.removeClipboardHistoryItem(historyDelegate.modelData)

                                ShellToolTip {
                                    parent: deleteItemButton
                                    visible: deleteItemButton.hovered
                                    text: "Remove"
                                }
                            }
                        }
                    }

                    ScrollBar.vertical: ScrollBar {
                        anchors.top: historyList.top
                        anchors.right: historyList.right
                        anchors.bottom: historyList.bottom
                    }

                    VerticalOverflowFade {
                        target: historyList
                        fadeColor: "#ee111722"
                        fadeHeight: 14
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.clipboardService.clipboardHistory.length === 0
                        text: "Clipboard history is empty"
                        color: "#8092ab"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
