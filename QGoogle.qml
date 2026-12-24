import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root

    required property var service

    screen: Quickshell.screens[0]
    visible: service.qGoogleOpen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: service.raisedCardModule === "qgoogle" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "qscrollite-qgoogle"
    WlrLayershell.keyboardFocus: visible && focusedInput
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { Region { item: card } }

    property real cardX: -500
    property real openTargetX: 12
    property real exitX: -500
    property bool closing: false
    property var focusedInput: null
    property string inputText: "https://www.google.com"
    property bool searching: false
    property bool hasResult: false
    property string resultTitle: ""
    property string resultText: ""
    property string statusText: ""
    property string lastUrl: "https://www.google.com"
    readonly property int cornerRadius: 14
    readonly property string defaultUrl: "https://www.google.com"
    readonly property string searchScriptPath:
        (Quickshell.env("HOME") || "") + "/.config/quickshell/GoogleSearch.py"

    readonly property var quickLinks: [
        { label: "Google",    url: "https://www.google.com" },
        { label: "Images",    url: "https://images.google.com" },
        { label: "Maps",      url: "https://maps.google.com" },
        { label: "Translate", url: "https://translate.google.com" },
        { label: "YouTube",   url: "https://www.youtube.com" },
        { label: "Gmail",     url: "https://mail.google.com" }
    ]

    function setInputFocus(field, focused) {
        if (focused) {
            focusedInput = field
            return
        }
        Qt.callLater(function() {
            if (!root || !field) return
            if (root.focusedInput === field && !field.activeFocus)
                root.focusedInput = null
        })
    }

    function releaseKeyboardFocus() {
        var field = focusedInput
        focusedInput = null
        if (field) field.focus = false
    }

    function focusAddressBar(selectAll) {
        if (!root.visible || root.closing) return
        Qt.callLater(function() {
            if (!root || !root.visible || root.closing || !addressField) return
            root.focusedInput = addressField
            addressField.forceActiveFocus()
            if (selectAll) addressField.selectAll()
            else addressField.cursorPosition = addressField.text.length
        })
    }

    function looksLikeUrl(raw) {
        var value = String(raw || "").trim()
        if (!value || /\s/.test(value)) return false
        if (/^https?:\/\//i.test(value)) return true
        return /^[a-z0-9-]+(\.[a-z0-9-]+)+([\/?#].*)?$/i.test(value)
    }

    function normalizeUrl(raw) {
        var value = String(raw || "").trim()
        if (!value) return defaultUrl
        if (/^https?:\/\//i.test(value)) return value
        return "https://" + value
    }

    function openInHeliumCard(url) {
        var target = normalizeUrl(url)
        lastUrl = target
        // Launch Helium in standalone app mode (already installed; no extra packages).
        Quickshell.execDetached(["helium-browser", "--app=" + target])
        root.close()
    }

    function openInBrowser(url) {
        var target = normalizeUrl(url)
        lastUrl = target
        if (service && service.openUrlAndFocusBrowser)
            service.openUrlAndFocusBrowser(target)
        else
            Qt.openUrlExternally(target)
        root.close()
    }

    function runInlineSearch(query) {
        var trimmed = String(query || "").trim()
        if (!trimmed) {
            openInHeliumCard(defaultUrl)
            return
        }
        if (searchProcess.running) {
            statusText = "Waiting for the current search to finish..."
            return
        }
        lastUrl = "https://www.google.com/search?q=" +
            encodeURIComponent(trimmed).replace(/%20/g, "+")
        hasResult = false
        resultTitle = ""
        resultText = ""
        statusText = "Fetching inline answer via GoogleSearch.py..."
        searching = true
        searchProcess.command = ["python3", searchScriptPath, trimmed]
        searchProcess.running = true
    }

    function submitInput() {
        var value = String(inputText || "").trim()
        if (!value) {
            openInHeliumCard(defaultUrl)
            return
        }
        if (looksLikeUrl(value)) {
            openInHeliumCard(value)
            return
        }
        runInlineSearch(value)
    }

    function copyResult() {
        if (!resultText) return
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "qgoogle-copy", resultText])
    }

    function updateOpenTarget() {
        var requestedX = PanelPlacement.oppositeTargetX(
            service, root.screen.x, root.width, card.width, 12, "qgoogle")
        var margin = Math.min(12, Math.max(0, (root.width - card.width) / 2))
        var maxX = Math.max(margin, root.width - card.width - margin)
        openTargetX = Math.max(margin, Math.min(requestedX, maxX))
    }

    function openFromOppositeSide() {
        Qt.callLater(function() {
            if (!root.visible || root.closing || root.width <= 0 || card.width <= 0) return
            root.updateOpenTarget()
            root.cardX = PanelPlacement.entryX(root.openTargetX, root.width, card.width, root.screen.x, 12)
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    function repositionAfterSwitcher(ignoreSwitcher) {
        Qt.callLater(function() {
            if (!root.visible || root.closing || (!ignoreSwitcher && PanelPlacement.switcherActive(root.service))) return
            root.updateOpenTarget()
            slideIn.stop()
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    function close() {
        if (closing) return
        closing = true
        releaseKeyboardFocus()
        exitX = PanelPlacement.entryX(cardX, root.width, card.width, root.screen.x, 12)
        slideOut.to = exitX
        slideOut.start()
    }

    Process {
        id: searchProcess
        running: false
        stdout: StdioCollector { id: searchOutput }
        stderr: StdioCollector { id: searchError }

        onExited: function(exitCode) {
            root.searching = false
            var raw = String(searchOutput.text || "").trim()
            if (!raw) {
                root.hasResult = false
                root.statusText = searchError.text.trim() ||
                    "Could not fetch inline result (exit " + exitCode + ")."
                return
            }
            try {
                var payload = JSON.parse(raw)
                if (payload.ok) {
                    root.hasResult = true
                    root.resultTitle = String(payload.title || "Google result")
                    root.resultText = String(payload.text || "")
                    root.statusText = ""
                } else {
                    root.hasResult = false
                    root.resultTitle = ""
                    root.resultText = ""
                    root.statusText = String(payload.message || "No server-rendered answer returned.")
                }
            } catch (e) {
                root.hasResult = false
                root.statusText = "Failed to parse GoogleSearch.py output."
            }
        }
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

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.close()
    }
    Shortcut {
        sequence: "Ctrl+L"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.focusAddressBar(true)
    }
    Shortcut {
        sequence: "Ctrl+O"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.openInHeliumCard(root.defaultUrl)
    }

    NumberAnimation {
        id: slideIn
        target: root
        property: "cardX"
        to: root.openTargetX
        duration: 280
        easing.type: Easing.OutCubic
        onFinished: root.focusAddressBar(true)
    }

    NumberAnimation {
        id: slideOut
        target: root
        property: "cardX"
        from: root.cardX
        to: root.exitX
        duration: 220
        easing.type: Easing.InCubic
        onFinished: root.service.closeQGoogle()
    }

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("qgoogle", function() {
                return { visible: root.visible && !root.closing, width: card.width, x: root.cardX }
            })
        }
        openFromOppositeSide()
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("qgoogle")
    }

    onWidthChanged: {
        if (visible && !closing && !slideIn.running && cardX !== openTargetX)
            openFromOppositeSide()
    }

    GlowBorder { targetItem: card; cornerRadius: card.radius }

    Rectangle {
        id: card
        width: Math.min(460, Math.max(280, root.width - 24))
        height: Math.min(content.implicitHeight + 28, root.height - 48)
        x: Math.min(root.cardX, Math.max(12, root.width - width - 12))
        y: Math.max(16, Math.round((root.height - height) / 2))
        radius: root.cornerRadius
        color: "#111722"
        border.color: "#3b4a63"
        border.width: 1

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onPressedChanged: {
                if (pressed) root.service.raiseCardModule("qgoogle")
            }
        }

        HoverHandler {
            id: cardHover
            onHoveredChanged: {
                if (!hovered) root.releaseKeyboardFocus()
            }
        }

        CardCloseButton {
            onClicked: root.close()
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: 28
                spacing: 8

                Text {
                    text: "󰊭"
                    color: "#abc7ff"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 16
                }

                Text {
                    text: "Google"
                    color: "#e2e8f0"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 16
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Super+G"
                    color: "#657188"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 10
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ShellTextField {
                    id: addressField
                    Layout.fillWidth: true
                    placeholderText: "https://www.google.com or search query"
                    text: root.inputText
                    selectByMouse: true
                    rightPadding: 28
                    onTextEdited: root.inputText = text
                    onAccepted: root.submitInput()
                    onActiveFocusChanged: root.setInputFocus(addressField, activeFocus)
                    Keys.onEscapePressed: root.close()

                    ShellButton {
                        id: clearBtn
                        anchors.right: parent.right
                        anchors.rightMargin: 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        leftPadding: 0
                        rightPadding: 0
                        font.pixelSize: 12
                        focusPolicy: Qt.NoFocus
                        visible: addressField.text.length > 0
                        text: "✕"
                        onClicked: {
                            root.inputText = ""
                            root.hasResult = false
                            root.resultTitle = ""
                            root.resultText = ""
                            root.statusText = ""
                            root.focusAddressBar(false)
                        }
                    }
                }

                ShellButton {
                    text: root.looksLikeUrl(root.inputText) ? "Open" : "Go"
                    accent: true
                    implicitWidth: 56
                    enabled: !root.searching
                    onClicked: root.submitInput()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ShellButton {
                    Layout.fillWidth: true
                    text: "Open google.com (app)"
                    accent: true
                    onClicked: root.openInHeliumCard(root.defaultUrl)
                }

                ShellButton {
                    text: "Browser"
                    implicitWidth: 82
                    onClicked: root.openInBrowser(
                        root.looksLikeUrl(root.inputText) ? root.inputText : root.lastUrl)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 3
                rowSpacing: 6
                columnSpacing: 6

                Repeater {
                    model: root.quickLinks
                    delegate: ShellButton {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 26
                        font.pixelSize: 11
                        text: modelData.label
                        onClicked: root.openInHeliumCard(modelData.url)
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.hasResult ? Math.min(240, resultTextArea.contentHeight + 48)
                    : Math.max(66, statusInfoText.implicitHeight + 24)
                radius: 8
                color: "#161d2a"
                border.color: "#2b364a"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.hasResult

                        Text {
                            text: root.resultTitle
                            color: "#abc7ff"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        ShellButton {
                            text: "Copy"
                            implicitHeight: 22
                            font.pixelSize: 10
                            onClicked: root.copyResult()
                        }

                        ShellButton {
                            text: "Open"
                            implicitHeight: 22
                            font.pixelSize: 10
                            onClicked: root.openInHeliumCard(root.lastUrl)
                        }
                    }

                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.hasResult
                        clip: true

                        TextArea {
                            id: resultTextArea
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            text: root.resultText
                            color: "#dce5f2"
                            selectionColor: "#5476a4"
                            selectedTextColor: "#ffffff"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 11
                            padding: 0
                            background: null
                        }
                    }

                    Text {
                        id: statusInfoText
                        Layout.fillWidth: true
                        visible: !root.hasResult
                        wrapMode: Text.WordWrap
                        color: root.searching ? "#abc7ff" : "#8092ab"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                        text: root.statusText.length > 0
                            ? root.statusText
                            : "Stock Quickshell 0.3.2 does not include QtWebEngine. Enter a search to check inline via GoogleSearch.py, or click \"Open google.com (app)\" to launch live google.com in Helium Browser."
                    }
                }
            }
        }
    }
}
