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
    visible: service.networkOpen
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.layer: service.raisedCardModule === "network" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "qscrollite-network-manager"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property real cardX: -600
    property real openTargetX: 12
    property string passwordPromptSsid: ""
    property bool showPassword: false

    function positionOppositeFocusedWindow() {
        openTargetX = PanelPlacement.oppositeTargetX(service, root.screen.x, root.width, card.width, 12, "network")
    }

    function openFromOppositeSide() {
        positionOppositeFocusedWindow()
        cardX = PanelPlacement.entryX(openTargetX, root.width, card.width, root.screen.x, 12)
        slideIn.to = openTargetX
        slideIn.restart()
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

    function signalGlyph(signal) {
        if (signal >= 75) return "󰤨"
        if (signal >= 50) return "󰤥"
        if (signal >= 25) return "󰤢"
        return "󰤟"
    }

    function requestWifiConnect(network) {
        if (!network) return
        if (!network.secured || network.saved) {
            passwordPromptSsid = ""
            passwordInput.text = ""
            root.service.connectWifi(network.ssid, "")
            return
        }
        passwordPromptSsid = network.ssid
        showPassword = false
        passwordInput.text = ""
        passwordInput.forceActiveFocus()
    }

    function submitPasswordConnect() {
        if (!passwordPromptSsid || !passwordInput.text) return
        var ssid = passwordPromptSsid
        var pw = passwordInput.text
        passwordPromptSsid = ""
        passwordInput.text = ""
        root.service.connectWifi(ssid, pw)
    }

    function cancelPasswordPrompt() {
        passwordPromptSsid = ""
        passwordInput.text = ""
        panelFocusScope.forceActiveFocus()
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

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("network", function() {
                return { visible: root.visible, width: card.width, x: root.cardX }
            })
        }
        service.raiseCardModule("network")
        openFromOppositeSide()
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("network")
    }

    Item {
        id: panelFocusScope
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (root.passwordPromptSsid.length > 0)
                root.cancelPasswordPrompt()
            else
                root.service.closeNetworkManager()
        }

        Rectangle {
            anchors.fill: parent
            color: "#35080c16"
            MouseArea {
                anchors.fill: parent
                onClicked: root.service.closeNetworkManager()
            }
        }

        GlowBorder { targetItem: card; cornerRadius: card.radius }

        Rectangle {
            id: card
            width: Math.min(390, root.width - 32)
            height: Math.min(520, root.height - 32)
            x: root.cardX
            y: (parent.height - height) / 2
            radius: 14
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1

            MouseArea { anchors.fill: parent; onClicked: {} }

            CardCloseButton {
                onClicked: root.service.closeNetworkManager()
            }

            ColumnLayout {
                z: 1
                anchors.fill: parent
                anchors.margins: 12
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    Layout.rightMargin: 24
                    spacing: 6

                    Text {
                        text: "Network"
                        color: "#e2e8f0"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 15
                    }

                    Rectangle {
                        implicitWidth: statusPillText.implicitWidth + 12
                        implicitHeight: 18
                        radius: 9
                        color: root.service.networkConnected ? "#19322b" : "#241d26"
                        border.color: root.service.networkConnected ? "#3b7a62" : "#5a3542"
                        border.width: 1

                        Text {
                            id: statusPillText
                            anchors.centerIn: parent
                            text: root.service.networkConnected ? "Connected" : "Offline"
                            color: root.service.networkConnected ? "#7ee0b8" : "#f09aa8"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 8
                        }
                    }

                    Item { Layout.fillWidth: true }

                    ShellButton {
                        font.pixelSize: 9
                        text: root.service.wifiEnabled ? "Wi-Fi off" : "Wi-Fi on"
                        enabled: !root.service.networkBusy
                        onClicked: root.service.toggleWifi()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: root.service.networkScanning
                            ? "Scanning for Wi-Fi networks…"
                            : (root.service.networkSummary
                                ? ("Active: " + root.service.networkSummary)
                                : "No active network connection")
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    ShellButton {
                        font.pixelSize: 9
                        text: root.service.networkScanning ? "Scanning…" : "Scan"
                        enabled: root.service.wifiEnabled && !root.service.networkScanning
                        onClicked: root.service.scanWifi()
                    }

                    ShellButton {
                        font.pixelSize: 9
                        text: "Refresh"
                        enabled: !root.service.networkDetailProcess.running
                        onClicked: root.service.refreshNetworkDetails()
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#283448" }

                Text {
                    Layout.fillWidth: true
                    visible: root.service.networkMessage.length > 0
                    text: root.service.networkMessage
                    color: "#abc7ff"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 9
                    wrapMode: Text.Wrap
                }

                Rectangle {
                    Layout.fillWidth: true
                    visible: root.passwordPromptSsid.length > 0
                    implicitHeight: passwordCol.implicitHeight + 16
                    radius: 8
                    color: "#151e2c"
                    border.color: "#5476a4"
                    border.width: 1

                    ColumnLayout {
                        id: passwordCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: "Password for " + root.passwordPromptSsid
                            color: "#dce5f2"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            ShellTextField {
                                id: passwordInput
                                Layout.fillWidth: true
                                implicitHeight: 28
                                font.pixelSize: 10
                                placeholderText: "Enter Wi-Fi password"
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                Keys.onReturnPressed: root.submitPasswordConnect()
                                Keys.onEscapePressed: root.cancelPasswordPrompt()
                            }

                            ShellButton {
                                implicitWidth: 28
                                implicitHeight: 28
                                font.pixelSize: 12
                                text: root.showPassword ? "󰈉" : "󰈈"
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Item { Layout.fillWidth: true }
                            ShellButton {
                                font.pixelSize: 9
                                text: "Cancel"
                                onClicked: root.cancelPasswordPrompt()
                            }
                            ShellButton {
                                accent: true
                                font.pixelSize: 9
                                text: "Connect"
                                enabled: passwordInput.text.length > 0 && !root.service.networkBusy
                                onClicked: root.submitPasswordConnect()
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Flickable {
                        anchors.fill: parent
                        clip: true
                        contentWidth: width
                        contentHeight: networkColumn.implicitHeight
                        ScrollBar.vertical: ScrollBar { }

                        Column {
                            id: networkColumn
                            width: parent.width
                            spacing: 6

                            Text {
                                visible: root.service.networkDevices.length > 0
                                text: "Interfaces"
                                color: "#8092ab"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 9
                            }

                            Repeater {
                                model: root.service.networkDevices
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isConnected: modelData.state.indexOf("connected") === 0
                                    width: networkColumn.width
                                    height: 44
                                    radius: 8
                                    color: "#151e2c"
                                    border.color: isConnected ? "#3b587d" : "#2b364a"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: modelData.type === "ethernet" ? "󰈀" : "󰖩"
                                            color: isConnected ? "#abc7ff" : "#8092ab"
                                            font.family: "JetBrainsMono Nerd Font Mono"
                                            font.pixelSize: 15
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.device + (modelData.connection ? (" · " + modelData.connection) : "")
                                                color: "#dce5f2"
                                                font.family: "JetBrainsMono Nerd Font Mono"
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.type + " · " + modelData.state
                                                color: "#8092ab"
                                                font.family: "JetBrainsMono Nerd Font Mono"
                                                font.pixelSize: 8
                                            }
                                        }

                                        ShellButton {
                                            font.pixelSize: 8
                                            visible: modelData.state !== "unavailable"
                                            text: isConnected ? "Disconnect" : "Connect"
                                            enabled: !root.service.networkBusy
                                            onClicked: isConnected
                                                ? root.service.disconnectDevice(modelData.device)
                                                : root.service.connectDevice(modelData.device)
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.service.wifiEnabled
                                topPadding: 4
                                text: "Wi-Fi Networks"
                                color: "#8092ab"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 9
                            }

                            Repeater {
                                model: root.service.wifiEnabled ? root.service.wifiNetworks : []
                                delegate: Rectangle {
                                    required property var modelData
                                    width: networkColumn.width
                                    height: 50
                                    radius: 8
                                    color: modelData.inUse ? "#182436" : "#151e2c"
                                    border.color: modelData.inUse ? "#5476a4" : "#2b364a"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.preferredWidth: 26
                                            spacing: 0
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: root.signalGlyph(modelData.signal)
                                                color: modelData.inUse ? "#abc7ff" : "#94a3b8"
                                                font.family: "JetBrainsMono Nerd Font Mono"
                                                font.pixelSize: 14
                                            }
                                            Text {
                                                Layout.alignment: Qt.AlignHCenter
                                                text: modelData.signal + "%"
                                                color: "#8092ab"
                                                font.family: "JetBrainsMono Nerd Font Mono"
                                                font.pixelSize: 7
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 5
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.ssid
                                                    color: "#dce5f2"
                                                    font.family: "JetBrainsMono Nerd Font Mono"
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                }
                                                Rectangle {
                                                    visible: modelData.inUse || modelData.saved
                                                    implicitWidth: badgeTxt.implicitWidth + 8
                                                    implicitHeight: 14
                                                    radius: 4
                                                    color: modelData.inUse ? "#1d3a2f" : "#1c2738"
                                                    border.color: modelData.inUse ? "#3b7a62" : "#3b4a63"
                                                    border.width: 1
                                                    Text {
                                                        id: badgeTxt
                                                        anchors.centerIn: parent
                                                        text: modelData.inUse ? "Active" : "Saved"
                                                        color: modelData.inUse ? "#7ee0b8" : "#94a3b8"
                                                        font.family: "JetBrainsMono Nerd Font Mono"
                                                        font.pixelSize: 7
                                                    }
                                                }
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: (modelData.secured ? "󰌾 " : "󰿆 ") + modelData.security
                                                color: "#8092ab"
                                                font.family: "JetBrainsMono Nerd Font Mono"
                                                font.pixelSize: 8
                                                elide: Text.ElideRight
                                            }
                                        }

                                        ShellButton {
                                            visible: modelData.saved
                                            font.pixelSize: 8
                                            text: "Forget"
                                            enabled: !root.service.networkBusy
                                            onClicked: root.service.forgetWifi(modelData.ssid)
                                        }

                                        ShellButton {
                                            font.pixelSize: 8
                                            accent: !modelData.inUse
                                            text: modelData.inUse ? "Disconnect" : "Connect"
                                            enabled: !root.service.networkBusy
                                            onClicked: {
                                                if (modelData.inUse) {
                                                    for (var i = 0; i < root.service.networkDevices.length; i++) {
                                                        var d = root.service.networkDevices[i]
                                                        if (d.type === "wifi" && d.state.indexOf("connected") === 0) {
                                                            root.service.disconnectDevice(d.device)
                                                            return
                                                        }
                                                    }
                                                } else {
                                                    root.requestWifiConnect(modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !root.service.wifiEnabled && root.service.networkDevices.length === 0
                        text: "Wi-Fi is turned off and no network interfaces were found."
                        width: parent.width - 32
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        color: "#8092ab"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 9
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Right-click the switcher network icon to toggle Wi-Fi."
                    color: "#64748b"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 8
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
