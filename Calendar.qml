import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root

    required property var service
    property bool compactClockOpen: false

    screen: Quickshell.screens[0]
    visible: true
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: service.raisedCardModule === "calendar" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-calendar"
    WlrLayershell.keyboardFocus: (!root.otherComponentOpen && cardHover.hovered)
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    readonly property bool otherSidePanelOpen: service.appMenuOpen || service.appMenuPending
        || service.gDictCalcOpen || service.qSysMonOpen || service.qNoteOpen
        || service.clipboardOpen || service.bluetoothOpen || service.idleConfigOpen
        || (service.wallpaperService && service.wallpaperService.selectorOpen)
    readonly property bool otherComponentOpen: service.open || service.clockOpen || root.compactClockOpen || otherSidePanelOpen
    readonly property real dayCellHeight: Math.max(10, Math.min(30, (root.height - 240) / 6))
    mask: Region { item: card }
    property real cardX: -500
    property real openTargetX: 12

    function positionOppositeFocusedWindow(preferCenter) {
        var totalWidth = card.width
        if (service && service.spreadCardsMode) {
            openTargetX = PanelPlacement.oppositeTargetX(service, root.screen.x,
                root.width, totalWidth, 12, "calendar")
            return
        }
        if (preferCenter && !(service && (service.forceCardsRight || service.forceCardsLeft))) {
            openTargetX = Math.round((root.width - totalWidth) / 2)
            return
        }
        var preferredX = PanelPlacement.oppositeTargetX(service, root.screen.x,
            root.width, totalWidth, 12, "calendar")
        if (otherSidePanelOpen && !(service && (service.forceCardsRight || service.forceCardsLeft))) {
            openTargetX = preferredX < root.width / 2
                ? root.width - totalWidth - 12 : 12
        } else {
            openTargetX = preferredX
        }
    }

    function openFromOppositeSide() {
        positionOppositeFocusedWindow(true)
        cardX = PanelPlacement.entryX(openTargetX, root.width,
            card.width, root.screen.x, 12)
        slideIn.to = openTargetX
        slideIn.restart()
    }

    function performReposition(ignoreSwitcher) {
        if (!root.visible || (!ignoreSwitcher && PanelPlacement.switcherActive(root.service))) return
        root.positionOppositeFocusedWindow(false)
        if (Math.abs(cardX - root.openTargetX) < 0.5) return
        slideIn.stop()
        slideIn.to = root.openTargetX
        slideIn.restart()
    }

    function repositionAfterSwitcher(ignoreSwitcher) {
        Qt.callLater(function() { root.performReposition(ignoreSwitcher === true) })
    }

    onOtherSidePanelOpenChanged: repositionAfterSwitcher()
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

    NumberAnimation {
        id: slideIn
        target: root
        property: "cardX"
        to: 0
        duration: 300
        easing.type: Easing.OutCubic
    }

    property var monthDate: {
        var now = new Date()
        return new Date(now.getFullYear(), now.getMonth(), 1)
    }
    property var selectedDate: new Date()
    property bool copiedDate: false
    property var days: []
    readonly property string monthTitle: Qt.formatDate(monthDate, "MMMM yyyy")
    readonly property string selectedDateLabel: Qt.formatDate(selectedDate, "dddd, d MMMM yyyy")

    Timer {
        id: copyFeedbackTimer
        interval: 1200
        repeat: false
        onTriggered: root.copiedDate = false
    }

    function copySelectedDate() {
        var text = Qt.formatDate(selectedDate, "yyyy-MM-dd")
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "calendar-copy", text])
        copiedDate = true
        copyFeedbackTimer.restart()
    }

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }

    function rebuildDays() {
        var first = new Date(monthDate.getFullYear(), monthDate.getMonth(), 1)
        var mondayOffset = (first.getDay() + 6) % 7
        var gridStart = new Date(first.getFullYear(), first.getMonth(), 1 - mondayOffset)
        var values = []

        for (var i = 0; i < 42; i++) {
            var date = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + i)
            values.push({
                date: date,
                day: date.getDate(),
                inMonth: date.getMonth() === monthDate.getMonth()
            })
        }
        days = values
    }

    function shiftMonth(amount) {
        monthDate = new Date(monthDate.getFullYear(), monthDate.getMonth() + amount, 1)
    }

    function selectDate(day) {
        selectedDate = day.date
        if (!day.inMonth) monthDate = new Date(day.date.getFullYear(), day.date.getMonth(), 1)
    }

    function closeCalendar() {
        service.closeCalendar()
    }

    onMonthDateChanged: rebuildDays()

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: root.closeCalendar()
        Keys.onLeftPressed: root.shiftMonth(-1)
        Keys.onRightPressed: root.shiftMonth(1)

        GlowBorder { targetItem: card; cornerRadius: card.radius }

        Rectangle {
            id: card
            width: Math.min(340, root.width - 32)
            height: Math.min(calendarColumn.implicitHeight + 24, root.height - 32)
            x: root.cardX
            y: (root.height - height) / 2
            clip: true
            radius: 12
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onPressedChanged: {
                    if (pressed) root.service.raiseCardModule("calendar")
                }
            }

            HoverHandler {
                id: cardHover
            }

            CardCloseButton {
                onClicked: root.closeCalendar()
            }

            ColumnLayout {
                id: calendarColumn
                z: 1
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 6
                        color: previousMouse.containsMouse ? "#273650" : "#161d2a"
                        border.color: previousMouse.containsMouse ? "#abc7ff" : "#2b364a"

                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;anchors.centerIn: parent
                            text: "‹"
                            color: previousMouse.containsMouse ? "#abc7ff" : "#8092ab"
                            font.pixelSize: 19
                        }

                        MouseArea {
                            id: previousMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.shiftMonth(-1)
                        }
                    }

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;Layout.fillWidth: true
                        text: root.monthTitle
                        color: "#e2e8f0"
                        font.pixelSize: 15
horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 6
                        color: nextMouse.containsMouse ? "#273650" : "#161d2a"
                        border.color: nextMouse.containsMouse ? "#abc7ff" : "#2b364a"

                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;anchors.centerIn: parent
                            text: "›"
                            color: nextMouse.containsMouse ? "#abc7ff" : "#8092ab"
                            font.pixelSize: 19
                        }

                        MouseArea {
                            id: nextMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.shiftMonth(1)
                        }
                    }

                    Item { Layout.preferredWidth: 24 }

                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    columnSpacing: 2
                    rowSpacing: 2

                    Repeater {
                        model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 18
                            text: modelData
                            color: modelData === "Sun" ? "#f87171"
                                : (modelData === "Sat" ? "#4ade80" : "#8290a7")
                            font.pixelSize: 10
horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    Repeater {
                        model: root.days

                        Rectangle {
                            required property var modelData
                            readonly property bool isToday: root.sameDay(modelData.date, root.service.clockNow)
                            readonly property bool isSelected: root.sameDay(modelData.date, root.selectedDate)
                            readonly property int dayOfWeek: modelData.date.getDay()
                            readonly property bool isSunday: dayOfWeek === 0
                            readonly property bool isSaturday: dayOfWeek === 6
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.dayCellHeight
                            radius: 6
                            color: isSelected ? "#22334f"
                                : (isToday ? "#1d2a3e"
                                : (dayMouse.containsMouse ? "#273650" : "transparent"))
                            border.color: isSelected ? "#abc7ff"
                                : (isToday ? "#5476a4" : "transparent")
                            border.width: isToday || isSelected ? 1 : 0

                            Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;anchors.centerIn: parent
                                text: modelData.day
                                color: !modelData.inMonth
                                    ? (isSunday ? "#8a424b" : (isSaturday ? "#386b51" : "#526078"))
                                    : (isSelected
                                        ? (isSunday ? "#fca5a5" : (isSaturday ? "#86efac" : "#ffffff"))
                                        : (isSunday ? "#f87171" : (isSaturday ? "#4ade80" : "#dce5f2")))
                                font.pixelSize: 11}

                            MouseArea {
                                id: dayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectDate(modelData)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light
                        Layout.fillWidth: true
                        text: root.selectedDateLabel
                        color: "#94a3b8"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        spacing: 0

                        Text {
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.weight: Font.Light
                            text: Qt.formatDateTime(root.service.clockNow, "HH")
                            color: "#94a3b8"
                            font.pixelSize: 10
                        }

                        Text {
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.weight: Font.Light
                            text: ":"
                            color: root.service.clockColonVisible ? "#94a3b8" : "#414957"
                            font.pixelSize: 10
                        }

                        Text {
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.weight: Font.Light
                            text: Qt.formatDateTime(root.service.clockNow, "mm")
                            color: "#94a3b8"
                            font.pixelSize: 10
                        }
                    }

                    Item {
                        Layout.preferredWidth: 2
                    }

                    Rectangle {
                        implicitWidth: root.copiedDate ? 52 : 42
                        implicitHeight: 24
                        radius: 6
                        color: root.copiedDate ? "#19332a" : (copyMouse.containsMouse ? "#273650" : "#161d2a")
                        border.color: root.copiedDate ? "#4ade80" : (copyMouse.containsMouse ? "#abc7ff" : "#2b364a")

                        Text {
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.weight: Font.Light
                            anchors.centerIn: parent
                            text: root.copiedDate ? "Copied" : "Copy"
                            color: root.copiedDate ? "#86efac" : (copyMouse.containsMouse ? "#abc7ff" : "#8092ab")
                            font.pixelSize: 10
                        }

                        MouseArea {
                            id: copyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copySelectedDate()
                        }
                    }

                    Rectangle {
                        implicitWidth: 48
                        implicitHeight: 24
                        radius: 6
                        color: todayMouse.containsMouse ? "#273650" : "#161d2a"
                        border.color: todayMouse.containsMouse ? "#abc7ff" : "#2b364a"

                        Text { font.family: "JetBrainsMono Nerd Font Mono"; font.weight: Font.Light;anchors.centerIn: parent
                            text: "Today"
                            color: todayMouse.containsMouse ? "#abc7ff" : "#8092ab"
                            font.pixelSize: 10}

                        MouseArea {
                            id: todayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var now = new Date()
                                root.selectedDate = now
                                root.monthDate = new Date(now.getFullYear(), now.getMonth(), 1)
                            }
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("calendar", function() {
                return { visible: root.visible, width: card.width, x: root.cardX }
            })
        }
        rebuildDays()
        if (visible) {
            Qt.callLater(function() {
                if (!root.visible) return
                openFromOppositeSide()
            })
        }
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("calendar")
    }
}
