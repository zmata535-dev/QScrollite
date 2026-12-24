import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root

    required property var service
    required property var idleService

    screen: Quickshell.screens[0]
    visible: true
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: service.raisedCardModule === "settings" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-qsetting"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    property real settingsCardX: -500
    property real settingsTargetX: 12

    function positionOppositeFocusedWindow() {
        settingsTargetX = PanelPlacement.oppositeTargetX(service, root.screen.x,
            root.width, card.width, 12, "qsetting")
    }

    function openFromOppositeSide() {
        positionOppositeFocusedWindow()
        settingsCardX = PanelPlacement.entryX(settingsTargetX, root.width, card.width,
            root.screen.x, 12)
        settingsSlide.to = settingsTargetX
        settingsSlide.restart()
    }

    function repositionAfterSwitcher(ignoreSwitcher) {
        Qt.callLater(function() {
            if (!root.visible || (!ignoreSwitcher && PanelPlacement.switcherActive(root.service))) return
            root.positionOppositeFocusedWindow()
            settingsSlide.stop()
            settingsSlide.to = root.settingsTargetX
            settingsSlide.restart()
        })
    }

    NumberAnimation {
        id: settingsSlide
        target: root
        property: "settingsCardX"
        to: root.settingsTargetX
        duration: 300
        easing.type: Easing.OutCubic
    }

    Connections {
        target: root.service
        function onActiveWindowIdChanged() {
            root.repositionAfterSwitcher()
        }
        function onOpenChanged() { if (!root.service.open) root.repositionAfterSwitcher() }
        function onAppSwitcherHoveredChanged() {
            if (!root.service.appSwitcherHovered) root.repositionAfterSwitcher()
        }
        function onMoveCardsRightRequested() { root.repositionAfterSwitcher(true) }
        function onMoveCardsLeftRequested() { root.repositionAfterSwitcher(true) }
    }

    property bool clockPreviewVisible: false
    property real clockPreviewFractureProgress: 0
    property real clockPreviewSlideProgress: 0
    property real clockPreviewSlideStartX: 0
    property bool clockPreviewClosing: false
    property int clockPreviewShatterSeed: 1
    property var clockPreviewNow: new Date()
    property bool clockPreviewColonVisible: true

    Timer {
        interval: 1000
        repeat: true
        running: root.clockPreviewVisible
        onTriggered: {
            root.clockPreviewNow = new Date()
            root.clockPreviewColonVisible = !root.clockPreviewColonVisible
        }
    }

    function closeCard() {
        service.idleConfigOpen = false
        service.refreshEmptyWorkspaceActionSelection()
    }

    function toggleClockPreview() {
        if (clockPreviewClosing) return
        if (!clockPreviewVisible) {
            clockPreviewFractureProgress = 0
            clockPreviewSlideProgress = 0
            clockPreviewVisible = true
        } else {
            if (service.clockShatterAnimationEnabled) {
                clockPreviewClosing = true
                clockPreviewShatterSeed = Math.floor(Math.random() * 2147483647)
                previewFractureAnimation.start()
            } else if (service.clockSlideAnimationEnabled) {
                clockPreviewClosing = true
                clockPreviewSlideStartX = clockPreviewCard.x
                previewSlideAnimation.start()
            } else {
                clockPreviewVisible = false
            }
        }
    }

    NumberAnimation {
        id: previewFractureAnimation
        target: root
        property: "clockPreviewFractureProgress"
        from: 0
        to: 1
        duration: 420
        easing.type: Easing.OutCubic
        onFinished: {
            root.clockPreviewVisible = false
            root.clockPreviewClosing = false
            root.clockPreviewFractureProgress = 0
        }
    }

    NumberAnimation {
        id: previewSlideAnimation
        target: root
        property: "clockPreviewSlideProgress"
        from: 0
        to: 1
        duration: 480
        easing.type: Easing.InCubic
        onFinished: {
            root.clockPreviewVisible = false
            root.clockPreviewClosing = false
            root.clockPreviewSlideProgress = 0
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: root.closeCard()

        Rectangle {
            anchors.fill: parent
            color: "#35080c16"

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeCard()
            }
        }

        GlowBorder {
            targetItem: clockPreviewCard
            cornerRadius: clockPreviewCard.radius
            visible: root.clockPreviewVisible
            opacity: 1 - Math.max(root.clockPreviewFractureProgress, root.clockPreviewSlideProgress)
        }

        Rectangle {
            id: clockPreviewCard
            x: root.clockPreviewSlideProgress > 0
                ? root.clockPreviewSlideStartX + ((root.width - width) / 2 - root.clockPreviewSlideStartX) * root.clockPreviewSlideProgress
                : (root.settingsTargetX + card.width / 2 > root.width / 2
                    ? Math.max(12, card.x - width - 24)
                    : Math.min(root.width - width - 12, card.x + card.width + 24))
            y: (root.height - height) / 2 - ((root.height + height) / 2) * root.clockPreviewSlideProgress
            width: Math.min(442, Math.max(204, (root.width - card.width - 64) * 0.85))
            height: 212
            radius: 14
            visible: root.clockPreviewVisible
            opacity: 1 - Math.max(root.clockPreviewFractureProgress, root.clockPreviewSlideProgress)
            scale: 1 - root.clockPreviewSlideProgress * 0.82
            color: Qt.rgba(17 / 255, 23 / 255, 34 / 255, root.idleService.clockCardBackgroundOpacity / 100)
            border.color: "#3b4a63"
            border.width: 1

            MouseArea { anchors.fill: parent; onClicked: {} }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: Qt.formatDateTime(root.clockPreviewNow, "HH")
                        color: root.idleService.idleClockTextColor
                        font.pixelSize: root.idleService.idleClockTextSize * Math.min(1, clockPreviewCard.width / 442)
horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.preferredWidth: 30
                        text: ":"
                        color: root.idleService.idleClockTextColor
                        opacity: root.clockPreviewColonVisible ? 1 : 0.18
                        font.pixelSize: root.idleService.idleClockTextSize * 0.94 * Math.min(1, clockPreviewCard.width / 442)
horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: Qt.formatDateTime(root.clockPreviewNow, "mm")
                        color: root.idleService.idleClockTextColor
                        font.pixelSize: root.idleService.idleClockTextSize * Math.min(1, clockPreviewCard.width / 442)
horizontalAlignment: Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                    Layout.bottomMargin: 14
                    text: Qt.formatDate(root.clockPreviewNow, "dddd, dd MMM yyyy")
                    color: root.idleService.idleDateTextColor
font.pixelSize: 17
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        GlassShatter {
            targetItem: clockPreviewCard
            progress: root.clockPreviewFractureProgress
            seed: root.clockPreviewShatterSeed
        }

        GlowBorder { targetItem: card; cornerRadius: card.radius }

        Rectangle {
            id: card
            width: root.clockPreviewVisible
                ? Math.min(420, Math.max(300, (root.width - 64) * 0.48))
                : Math.min(420, root.width - 32)
            height: Math.min(620, root.height - 32)
            x: root.settingsCardX
            y: (root.height - height) / 2
            radius: 14
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            CardCloseButton {
                onClicked: root.closeCard()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Layout.rightMargin: 24

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: "Settings"
                        color: "#e2e8f0"
                        font.pixelSize: 14}

                    ShellButton {
                        id: restartShellButton
                        font.pixelSize: 11
                        text: "⟳ Restart"
                        onClicked: root.service.restartQuickshell()
                        ShellToolTip {
                            parent: restartShellButton
                            visible: restartShellButton.hovered
                            text: "Restart Quickshell"
                        }
                    }

                    ShellButton {
                        font.pixelSize: 10
                        text: root.idleService.idleApplyProcess.running ? "Applying…" : "Apply"
                        accent: true
                        enabled: !root.idleService.idleApplyProcess.running
                        onClicked: root.idleService.applyIdleSettings()
                    }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: "#283448" }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 4

                    ShellCheckBox {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Use native IdleMonitor (disable hypridle)"
                        checked: root.idleService.useNativeIdleMonitor
                        onToggled: root.idleService.useNativeIdleMonitor = checked
                    }

                    ShellCheckBox {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Compact clock during media playback"
                        checked: root.idleService.compactClockOnMediaPlaying
                        onToggled: root.idleService.compactClockOnMediaPlaying = checked
                    }

                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Clock card on idle"
                        checked: root.idleService.clockCardEnabled
                        onToggled: root.idleService.clockCardEnabled = checked
                    }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        enabled: root.idleService.clockCardEnabled
                        from: 1; to: 3600; editable: true
                        value: root.idleService.idleClockTimeout
                        onValueModified: root.idleService.idleClockTimeout = value
                    }

                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Dim display on idle"
                        checked: root.idleService.dimDisplayEnabled
                        onToggled: root.idleService.dimDisplayEnabled = checked
                    }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        enabled: root.idleService.dimDisplayEnabled
                        from: 1; to: 3600; editable: true
                        value: root.idleService.idleDimTimeout
                        onValueModified: root.idleService.idleDimTimeout = value
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Turn display off"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        from: 1; to: 3600; editable: true
                        value: root.idleService.idleDisplayOffTimeout
                        onValueModified: root.idleService.idleDisplayOffTimeout = value
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Lock screen"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        from: 1; to: 3600; editable: true
                        value: root.idleService.idleLockTimeout
                        onValueModified: root.idleService.idleLockTimeout = value
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Show on Empty Workspace"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellComboBox {
                        id: emptyWorkspaceActionBox
                        Layout.fillWidth: true
                        font.pixelSize: 9
                        model: ["Nothing", "Clock card", "AppSwitcher", "Calendar"]
                        currentIndex: root.idleService.emptyWorkspaceAction === "clock" ? 1
                            : (root.idleService.emptyWorkspaceAction === "switcher" ? 2
                            : (root.idleService.emptyWorkspaceAction === "calendar" ? 3 : 0))
                        onActivated: function(index) {
                            var act = ["none", "clock", "switcher", "calendar"][index]; root.idleService.emptyWorkspaceAction = act; root.service.selectEmptyWorkspaceAction(act)
                        }
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Notification timeout (s)"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        from: 1; to: 3600; editable: true
                        value: root.service.notificationService.timeoutSeconds
                        onValueModified: root.service.notificationService.setTimeoutSeconds(value)
                    }

                    Text {
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.weight: Font.Light
                        text: "Local weather location"
                        color: "#dce5f2"
                        font.pixelSize: 10
                    }
                    ShellTextField {
                        id: localWeatherLocationField
                        Layout.fillWidth: true
                        implicitHeight: 20
                        font.pixelSize: 9
                        text: root.idleService.localWeatherLocation
                        placeholderText: "City, region or country"
                        maximumLength: 128
                        onEditingFinished: {
                            var place = text.trim()
                            if (place.length) root.idleService.localWeatherLocation = place
                            else text = root.idleService.localWeatherLocation
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: "Icon theme (GTK + Qt)"
                        color: "#dce5f2"
                        font.pixelSize: 10
                    }

                    ShellTextField {
                        Layout.preferredWidth: 150
                        implicitHeight: 20
                        font.pixelSize: 9
                        text: root.idleService.iconTheme
                        placeholderText: "Suru++"
                        maximumLength: 64
                        onEditingFinished: {
                            var value = text.trim()
                            if (/^[A-Za-z0-9._ +()-]+$/.test(value)) {
                                root.idleService.iconTheme = value
                            } else {
                                text = root.idleService.iconTheme
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#283448" }

                Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;text: "App & Column Switcher"
                    color: "#abc7ff"
                    font.pixelSize: 11}

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 16
                    rowSpacing: 2
                    ShellCheckBox {
                        Layout.alignment: Qt.AlignLeft
                        font.pixelSize: 10
                        text: "Show RSS"
                        checked: root.idleService.showRssUsage
                        onToggled: root.idleService.showRssUsage = checked
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.weight: Font.Light
                            text: "Auto-hide (s)"
                            color: "#dce5f2"
                            font.pixelSize: 10
                        }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 0; to: 60; editable: true
                            value: root.idleService.appSwitcherAutoHideTimeout
                            onValueModified: root.idleService.appSwitcherAutoHideTimeout = value
                        }
                    }

                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Narrow (%)"; color: "#dce5f2"; font.pixelSize: 10 }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 10; to: 100; editable: true
                            value: root.idleService.columnWidthSmall
                            onValueModified: root.idleService.columnWidthSmall = value
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Normal (%)"; color: "#dce5f2"; font.pixelSize: 10 }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 10; to: 100; editable: true
                            value: root.idleService.columnWidthMedium
                            onValueModified: root.idleService.columnWidthMedium = value
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Wide (%)"; color: "#dce5f2"; font.pixelSize: 10 }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 10; to: 100; editable: true
                            value: root.idleService.columnWidthLarge
                            onValueModified: root.idleService.columnWidthLarge = value
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#283448" }

                RowLayout {
                    Layout.fillWidth: true

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: "Clock card appearance"
                        color: "#abc7ff"
                        font.pixelSize: 11}

                    ShellButton {

                        font.pixelSize: 10
                        text: root.clockPreviewVisible ? "Hide preview" : "Preview"
                        enabled: !root.clockPreviewClosing
                        onClicked: root.toggleClockPreview()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Shattered Glass"
                        checked: root.idleService.clockShatterAnimationEnabled
                        onToggled: {
                            root.idleService.clockShatterAnimationEnabled = checked
                            if (checked) root.idleService.clockSlideAnimationEnabled = false
                        }
                    }
                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Slide"
                        checked: root.idleService.clockSlideAnimationEnabled
                        onToggled: {
                            root.idleService.clockSlideAnimationEnabled = checked
                            if (checked) root.idleService.clockShatterAnimationEnabled = false
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light
                        text: "Clock color"
                        color: "#dce5f2"
                        font.pixelSize: 10
                    }

                    Rectangle {
                        width: 20
                        height: 20
                        radius: 6
                        color: root.idleService.idleClockTextColor
                        border.color: "#64748b"
                    }

                    ShellTextField {

                        implicitHeight: 20

                        font.pixelSize: 9
                        id: colorField
                        Layout.preferredWidth: 72
                        Layout.minimumWidth: 60
                        text: root.idleService.idleClockTextColor
                        placeholderText: "#e2e8f0"
                        maximumLength: 7
                        onEditingFinished: {
                            if (/^#[0-9a-fA-F]{6}$/.test(text)) {
                                root.idleService.idleClockTextColor = text
                            } else {
                                text = root.idleService.idleClockTextColor
                            }
                        }
                    }
                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light
                        text: "Date color"
                        color: "#dce5f2"
                        font.pixelSize: 10
                    }
                    Rectangle {
                        width: 20
                        height: 20
                        radius: 6
                        color: root.idleService.idleDateTextColor
                        border.color: "#64748b"
                    }
                    ShellTextField {
                        implicitHeight: 20
                        font.pixelSize: 9
                        id: dateColorField
                        Layout.preferredWidth: 72
                        Layout.minimumWidth: 60
                        text: root.idleService.idleDateTextColor
                        placeholderText: "#94a3b8"
                        maximumLength: 7
                        onEditingFinished: {
                            if (/^#[0-9a-fA-F]{6}$/.test(text)) {
                                root.idleService.idleDateTextColor = text
                            } else {
                                text = root.idleService.idleDateTextColor
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Clock size"; color: "#dce5f2"; font.pixelSize: 10 }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 32; to: 160; editable: true
                            value: root.idleService.idleClockTextSize
                            onValueModified: root.idleService.idleClockTextSize = value
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Compact size"; color: "#dce5f2"; font.pixelSize: 10 }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 12; to: 72; editable: true
                            value: root.idleService.compactClockTextSize
                            onValueModified: root.idleService.compactClockTextSize = value
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Opacity (%)"; color: "#dce5f2"; font.pixelSize: 10 }
                        ShellSpinBox {
                            implicitHeight: 20
                            font.pixelSize: 9
                            Layout.fillWidth: true
                            from: 0; to: 100; editable: true
                            value: root.idleService.clockCardBackgroundOpacity
                            onValueModified: root.idleService.clockCardBackgroundOpacity = value
                        }
                    }
                }

                Item { Layout.fillHeight: true; Layout.minimumHeight: 0 }

                RowLayout {
                    Layout.fillWidth: true

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: root.idleService.idleApplyStatus
                        color: root.idleService.idleApplyStatus.indexOf("Could not") === 0 ? "#ffb4ab" : "#94a3b8"
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("qsetting", function() {
                return { visible: root.visible, width: card.width, x: root.settingsCardX }
            })
        }
        service.raiseCardModule("settings")
        openFromOppositeSide()
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("qsetting")
    }
}
