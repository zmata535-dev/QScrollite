import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root
    required property var service

    screen: Quickshell.screens[0]
    visible: service.qTextPickerOpen
    color: "#99080c16"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: service.raisedCardModule === "qtextpicker" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-qtextpicker"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    property real cardX: -700
    property real openTargetX: 16

    function positionOppositeFocusedWindow() {
        var targetX = PanelPlacement.oppositeTargetX(service, root.screen.x,
            root.width, card.width, 16, "qtextpicker")
        var margin = Math.min(16, Math.max(0, (root.width - card.width) / 2))
        openTargetX = Math.max(margin, Math.min(targetX, root.width - card.width - margin))
    }

    function openFromOppositeSide() {
        Qt.callLater(function() {
            if (!root.visible || card.width <= 0 || root.width <= 0) return
            root.positionOppositeFocusedWindow()
            root.cardX = PanelPlacement.entryX(root.openTargetX, root.width, card.width, root.screen.x, 16)
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    function repositionAfterFocusChange(ignoreSwitcher) {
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
        function onActiveWindowIdChanged() { root.repositionAfterFocusChange() }
        function onOpenChanged() { if (!root.service.open) root.repositionAfterFocusChange() }
        function onAppSwitcherHoveredChanged() {
            if (!root.service.appSwitcherHovered) root.repositionAfterFocusChange()
        }
        function onMoveCardsRightRequested() { root.repositionAfterFocusChange(true) }
        function onMoveCardsLeftRequested() { root.repositionAfterFocusChange(true) }
        function onQTextPickerImageVersionChanged() { card.resetZoom() }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.close()
    }

    onVisibleChanged: {
        if (visible) openFromOppositeSide()
        else slideIn.stop()
    }
    onWidthChanged: {
        if (visible && !slideIn.running && cardX !== openTargetX)
            openFromOppositeSide()
    }
    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("qtextpicker", function() {
                return { visible: root.visible, width: card.width, x: root.cardX }
            })
        }
        if (visible) openFromOppositeSide()
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("qtextpicker")
    }

    function close() { service.qTextPickerOpen = false }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: if (root.service.clockOpen) root.service.closeClockOnActivity()
        onClicked: root.close()
    }

    GlowBorder { targetItem: card; cornerRadius: card.radius }

    Rectangle {
        id: card
        readonly property bool hasImage: root.service.qTextPickerImagePath !== ""
        readonly property bool stacked: !!root.service.qTextPickerStacked
        property real imageZoom: 1.0

        function setZoom(nextZoom) {
            var clamped = Math.max(1.0, Math.min(5.0, Math.round(nextZoom * 100) / 100))
            if (clamped === imageZoom) return
            var prevZoom = imageZoom
            imageZoom = clamped
            if (clamped <= 1.0) {
                imageFlick.contentX = 0
                imageFlick.contentY = 0
            } else if (imageFlick.width > 0 && imageFlick.height > 0) {
                var centerRatioX = (imageFlick.contentX + imageFlick.width / 2) / Math.max(1, imageFlick.width * prevZoom)
                var centerRatioY = (imageFlick.contentY + imageFlick.height / 2) / Math.max(1, imageFlick.height * prevZoom)
                var maxX = Math.max(0, imageFlick.width * clamped - imageFlick.width)
                var maxY = Math.max(0, imageFlick.height * clamped - imageFlick.height)
                imageFlick.contentX = Math.max(0, Math.min(maxX, centerRatioX * imageFlick.width * clamped - imageFlick.width / 2))
                imageFlick.contentY = Math.max(0, Math.min(maxY, centerRatioY * imageFlick.height * clamped - imageFlick.height / 2))
            }
        }

        function resetZoom() {
            setZoom(1.0)
        }

        x: root.cardX
        anchors.verticalCenter: parent.verticalCenter
        width: (hasImage && !stacked) ? Math.min(920, root.width - 32) : Math.min(640, root.width - 32)
        height: (hasImage && stacked) ? Math.min(720, root.height - 40) : Math.min(580, root.height - 40)
        onWidthChanged: if (root.visible && !slideIn.running) root.repositionAfterFocusChange()
        radius: 14
        color: "#111722"
        border.color: "#3b4a63"
        border.width: 1
        MouseArea {
            anchors.fill: parent
            onPressed: root.service.raiseCardModule("qtextpicker")
        }

        CardCloseButton {
            onClicked: root.close()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: 24
                Text {
                    text: "Screen Capture"
                    color: "#e2e8f0"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }
                Item { Layout.fillWidth: true }
            }

            Text {
                Layout.fillWidth: true
                text: "Drag over any screen area to capture an image. Extracted text is editable, and the image can be copied or saved."
                color: "#9aa8be"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ShellButton {
                    text: service.qTextPickerCapturing ? "Selecting…" : "Capture area"
                    accent: true
                    enabled: !service.qTextPickerCapturing && !service.qTextPickerRefining
                    onClicked: service.captureScreenText()
                }
                ShellButton {
                    text: service.qTextPickerRefining ? "Refining…" : "Refine text"
                    enabled: !service.qTextPickerCapturing && !service.qTextPickerRefining &&
                        (card.hasImage || service.qTextPickerResult.length > 0)
                    onClicked: service.refineQTextPicker()
                }
                ShellButton {
                    text: "Copy text"
                    enabled: service.qTextPickerResult.length > 0
                    onClicked: service.copyQTextPickerResult()
                }
                ShellButton {
                    text: "Clipboard"
                    onClicked: service.openClipboardManager()
                }
                ShellButton {
                    text: "Clear"
                    enabled: !service.qTextPickerCapturing && !service.qTextPickerRefining &&
                        (card.hasImage || service.qTextPickerResult.length > 0)
                    onClicked: service.clearQTextPickerCapture()
                }
                Item { Layout.fillWidth: true }
                ShellButton {
                    id: layoutModeButton
                    visible: card.hasImage
                    implicitWidth: 34
                    implicitHeight: 30
                    onClicked: service.qTextPickerStacked = !service.qTextPickerStacked
                    contentItem: Item {
                        implicitWidth: 18
                        implicitHeight: 16

                        Row {
                            anchors.centerIn: parent
                            visible: card.stacked
                            spacing: 3
                            Repeater {
                                model: 2
                                Rectangle {
                                    width: 6
                                    height: 12
                                    radius: 1
                                    color: "transparent"
                                    border.width: 1
                                    border.color: layoutModeButton.hovered ? "#abc7ff" : "#dce5f2"
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            visible: !card.stacked
                            spacing: 3
                            Repeater {
                                model: 2
                                Rectangle {
                                    width: 14
                                    height: 5
                                    radius: 1
                                    color: "transparent"
                                    border.width: 1
                                    border.color: layoutModeButton.hovered ? "#abc7ff" : "#dce5f2"
                                }
                            }
                        }
                    }
                    ShellToolTip {
                        parent: layoutModeButton
                        visible: layoutModeButton.hovered
                        text: card.stacked ? "Show image and text side by side" : "Stack image above text"
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: service.qTextPickerStatus
                color: service.qTextPickerStatus.indexOf("failed") >= 0 ||
                    service.qTextPickerStatus.indexOf("Install") === 0 ||
                    service.qTextPickerStatus.indexOf("Could not") === 0 ? "#ffb4ab" : "#abc7ff"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: (card.hasImage && !card.stacked) ? 2 : 1
                columnSpacing: 12
                rowSpacing: 12

                // ── Captured Image Pane ──
                Rectangle {
                    visible: card.hasImage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    color: "#0b1019"
                    radius: 8
                    border.color: "#273448"
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "Captured image"
                                color: "#9aa8be"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                            }

                            Text {
                                visible: imagePreview.status === Image.Ready
                                text: imagePreview.sourceSize.width + "×" + imagePreview.sourceSize.height
                                color: "#657188"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 9
                            }

                            Item { Layout.fillWidth: true }

                            ShellButton {
                                text: "-"
                                implicitWidth: 24
                                implicitHeight: 24
                                font.pixelSize: 11
                                enabled: card.imageZoom > 1.0
                                onClicked: card.setZoom(card.imageZoom - 0.25)
                            }

                            ShellButton {
                                text: Math.round(card.imageZoom * 100) + "%"
                                implicitHeight: 24
                                font.pixelSize: 9
                                enabled: card.imageZoom > 1.0
                                onClicked: card.resetZoom()
                            }

                            ShellButton {
                                text: "+"
                                implicitWidth: 24
                                implicitHeight: 24
                                font.pixelSize: 11
                                enabled: card.imageZoom < 5.0
                                onClicked: card.setZoom(card.imageZoom + 0.25)
                            }

                            ShellButton {
                                text: "Copy"
                                implicitHeight: 24
                                font.pixelSize: 10
                                enabled: card.hasImage
                                onClicked: service.copyQTextPickerImage()
                            }

                            ShellButton {
                                text: "Save image"
                                implicitHeight: 24
                                font.pixelSize: 10
                                enabled: card.hasImage
                                onClicked: service.saveQTextPickerImage()
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: "#070b12"
                            radius: 6
                            border.color: "#1b2434"
                            clip: true

                            Flickable {
                                id: imageFlick
                                anchors.fill: parent
                                anchors.margins: 4
                                clip: true
                                contentWidth: Math.max(width, width * card.imageZoom)
                                contentHeight: Math.max(height, height * card.imageZoom)
                                boundsBehavior: Flickable.StopAtBounds
                                interactive: card.imageZoom > 1.0

                                Image {
                                    id: imagePreview
                                    width: imageFlick.width * card.imageZoom
                                    height: imageFlick.height * card.imageZoom
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    mipmap: true
                                    cache: false
                                    asynchronous: true
                                    source: card.hasImage
                                        ? ("file://" + root.service.qTextPickerImagePath + "?v=" + root.service.qTextPickerImageVersion)
                                        : ""
                                }

                                TapHandler {
                                    onDoubleTapped: card.setZoom(card.imageZoom > 1.0 ? 1.0 : 2.0)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    cursorShape: card.imageZoom > 1.0 ? Qt.OpenHandCursor : Qt.ArrowCursor
                                    onWheel: function(wheel) {
                                        var delta = wheel.angleDelta.y > 0 ? 0.25 : -0.25
                                        card.setZoom(card.imageZoom + delta)
                                        wheel.accepted = true
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Extracted Text Pane ──
                ScrollView {
                    id: resultScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    clip: true
                    ScrollBar.vertical.policy: ScrollBar.AsNeeded
                    background: Rectangle {
                        color: "#0b1019"
                        radius: 8
                        border.color: resultArea.activeFocus ? "#5476a4" : "#273448"
                    }

                    TextArea {
                        id: resultArea
                        width: resultScroll.availableWidth
                        padding: 10
                        Component.onCompleted: text = service.qTextPickerResult
                        placeholderText: "Captured text appears here…"
                        color: "#e2e8f0"
                        placeholderTextColor: "#728097"
                        selectionColor: "#5476a4"
                        selectedTextColor: "#ffffff"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        background: null
                        onTextChanged: {
                            if (text !== service.qTextPickerResult)
                                service.qTextPickerResult = text
                        }

                        Connections {
                            target: root.service
                            function onQTextPickerResultChanged() {
                                if (resultArea.text !== root.service.qTextPickerResult)
                                    resultArea.text = root.service.qTextPickerResult
                            }
                        }
                    }
                }
            }

        }
    }
}
