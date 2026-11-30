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
            root.width, card.width, 12)
    }

    function openFromOppositeSide() {
        positionOppositeFocusedWindow()
        settingsCardX = PanelPlacement.entryX(settingsTargetX, root.width, card.width,
            root.screen.x, 12)
        settingsSlide.to = settingsTargetX
        settingsSlide.restart()
    }

    function repositionAfterSwitcher() {
        Qt.callLater(function() {
            if (!root.visible || PanelPlacement.switcherActive(root.service)) return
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
        function onMoveCardsRightRequested() { root.repositionAfterSwitcher() }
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
            color: Qt.rgba(17 / 255, 23 / 255, 34 / 255, root.service.clockCardBackgroundOpacity / 100)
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
                        color: root.service.idleClockTextColor
                        font.pixelSize: root.service.idleClockTextSize * Math.min(1, clockPreviewCard.width / 442)
horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.preferredWidth: 30
                        text: ":"
                        color: root.service.idleClockTextColor
                        opacity: root.clockPreviewColonVisible ? 1 : 0.18
                        font.pixelSize: root.service.idleClockTextSize * 0.94 * Math.min(1, clockPreviewCard.width / 442)
horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: Qt.formatDateTime(root.clockPreviewNow, "mm")
                        color: root.service.idleClockTextColor
                        font.pixelSize: root.service.idleClockTextSize * Math.min(1, clockPreviewCard.width / 442)
horizontalAlignment: Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                    Layout.bottomMargin: 14
                    text: Qt.formatDate(root.clockPreviewNow, "dddd, dd MMM yyyy")
                    color: root.service.idleDateTextColor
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

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: "Settings"
                        color: "#e2e8f0"
                        font.pixelSize: 14}

                    ShellButton {
                        font.pixelSize: 10
                        text: root.service.idleApplyProcess.running ? "Applying…" : "Apply"
                        accent: true
                        enabled: !root.service.idleApplyProcess.running
                        onClicked: root.service.applyIdleSettings()
                    }

                    Rectangle {
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 6
                        color: closeMouse.containsMouse ? "#3b1e28" : "#161d2a"
                        border.color: closeMouse.containsMouse ? "#ff6b81" : "#2b364a"

                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;anchors.centerIn: parent
                            text: "✕"
                            color: closeMouse.containsMouse ? "#ffb3ba" : "#8092ab"
                            font.pixelSize: 11
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeCard()
                        }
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
                        checked: root.service.useNativeIdleMonitor
                        onToggled: root.service.useNativeIdleMonitor = checked
                    }

                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Compact clock on idle"
                        checked: root.service.compactClockEnabled
                        onToggled: root.service.compactClockEnabled = checked
                    }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        enabled: root.service.compactClockEnabled
                        from: 1; to: 3600; editable: true
                        value: root.service.compactClockTimeout
                        onValueModified: root.service.compactClockTimeout = value
                    }

                    ShellCheckBox {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Compact clock during media playback"
                        enabled: root.service.compactClockEnabled
                        checked: root.service.compactClockOnMediaPlaying
                        onToggled: root.service.compactClockOnMediaPlaying = checked
                    }

                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Clock card on idle"
                        checked: root.service.clockCardEnabled
                        onToggled: root.service.clockCardEnabled = checked
                    }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        enabled: root.service.clockCardEnabled
                        from: 1; to: 3600; editable: true
                        value: root.service.idleClockTimeout
                        onValueModified: root.service.idleClockTimeout = value
                    }

                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Dim display on idle"
                        checked: root.service.dimDisplayEnabled
                        onToggled: root.service.dimDisplayEnabled = checked
                    }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        enabled: root.service.dimDisplayEnabled
                        from: 1; to: 3600; editable: true
                        value: root.service.idleDimTimeout
                        onValueModified: root.service.idleDimTimeout = value
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Turn display off"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        from: 1; to: 3600; editable: true
                        value: root.service.idleDisplayOffTimeout
                        onValueModified: root.service.idleDisplayOffTimeout = value
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Lock screen"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellSpinBox {
                        implicitHeight: 20
                        font.pixelSize: 9
                        Layout.fillWidth: true
                        from: 1; to: 3600; editable: true
                        value: root.service.idleLockTimeout
                        onValueModified: root.service.idleLockTimeout = value
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light; text: "Show on Empty Workspace"; color: "#dce5f2"; font.pixelSize: 10 }
                    ShellComboBox {
                        id: emptyWorkspaceActionBox
                        Layout.fillWidth: true
                        font.pixelSize: 9
                        model: ["Nothing", "Clock card", "AppSwitcher", "Calendar"]
                        currentIndex: root.service.emptyWorkspaceAction === "clock" ? 1
                            : (root.service.emptyWorkspaceAction === "switcher" ? 2
                            : (root.service.emptyWorkspaceAction === "calendar" ? 3 : 0))
                        onActivated: function(index) {
                            root.service.selectEmptyWorkspaceAction(["none", "clock", "switcher", "calendar"][index])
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
                        text: root.service.localWeatherLocation
                        placeholderText: "City, region or country"
                        maximumLength: 128
                        onEditingFinished: {
                            var place = text.trim()
                            if (place.length) root.service.localWeatherLocation = place
                            else text = root.service.localWeatherLocation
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
                        text: root.service.iconTheme
                        placeholderText: "Suru++"
                        maximumLength: 64
                        onEditingFinished: {
                            var value = text.trim()
                            if (/^[A-Za-z0-9._ +()-]+$/.test(value)) {
                                root.service.iconTheme = value
                            } else {
                                text = root.service.iconTheme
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
                        checked: root.service.showRssUsage
                        onToggled: root.service.showRssUsage = checked
                    }
                    ShellCheckBox {
                        Layout.alignment: Qt.AlignLeft
                        font.pixelSize: 10
                        text: "Auto-hide"
                        checked: root.service.autoHideAppSwitcherOnPointerLeave
                        onToggled: root.service.autoHideAppSwitcherOnPointerLeave = checked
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
                            value: root.service.columnWidthSmall
                            onValueModified: root.service.columnWidthSmall = value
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
                            value: root.service.columnWidthMedium
                            onValueModified: root.service.columnWidthMedium = value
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
                            value: root.service.columnWidthLarge
                            onValueModified: root.service.columnWidthLarge = value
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
                        checked: root.service.clockShatterAnimationEnabled
                        onToggled: {
                            root.service.clockShatterAnimationEnabled = checked
                            if (checked) root.service.clockSlideAnimationEnabled = false
                        }
                    }
                    ShellCheckBox {
                        Layout.fillWidth: true
                        font.pixelSize: 10
                        text: "Slide"
                        checked: root.service.clockSlideAnimationEnabled
                        onToggled: {
                            root.service.clockSlideAnimationEnabled = checked
                            if (checked) root.service.clockShatterAnimationEnabled = false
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
                        color: root.service.idleClockTextColor
                        border.color: "#64748b"
                    }

                    ShellTextField {

                        implicitHeight: 20

                        font.pixelSize: 9
                        id: colorField
                        Layout.preferredWidth: 72
                        Layout.minimumWidth: 60
                        text: root.service.idleClockTextColor
                        placeholderText: "#e2e8f0"
                        maximumLength: 7
                        onEditingFinished: {
                            if (/^#[0-9a-fA-F]{6}$/.test(text)) {
                                root.service.idleClockTextColor = text
                            } else {
                                text = root.service.idleClockTextColor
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
                        color: root.service.idleDateTextColor
                        border.color: "#64748b"
                    }
                    ShellTextField {
                        implicitHeight: 20
                        font.pixelSize: 9
                        id: dateColorField
                        Layout.preferredWidth: 72
                        Layout.minimumWidth: 60
                        text: root.service.idleDateTextColor
                        placeholderText: "#94a3b8"
                        maximumLength: 7
                        onEditingFinished: {
                            if (/^#[0-9a-fA-F]{6}$/.test(text)) {
                                root.service.idleDateTextColor = text
                            } else {
                                text = root.service.idleDateTextColor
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
                            value: root.service.idleClockTextSize
                            onValueModified: root.service.idleClockTextSize = value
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
                            value: root.service.compactClockTextSize
                            onValueModified: root.service.compactClockTextSize = value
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
                            value: root.service.clockCardBackgroundOpacity
                            onValueModified: root.service.clockCardBackgroundOpacity = value
                        }
                    }
                }

                Item { Layout.fillHeight: true; Layout.minimumHeight: 0 }

                RowLayout {
                    Layout.fillWidth: true

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: root.service.idleApplyStatus
                        color: root.service.idleApplyStatus.indexOf("Could not") === 0 ? "#ffb4ab" : "#94a3b8"
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        service.raiseCardModule("settings")
        openFromOppositeSide()
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
}
