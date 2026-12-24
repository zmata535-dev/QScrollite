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
    readonly property color accentColor: "#abc7ff"

    screen: Quickshell.screens[0]
    visible: service.qSysMonOpen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: service.raisedCardModule === "sysmon" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-qsysmon"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {
        Region { item: card }
        Region { item: closeButton }
    }
    property real cardX: -400
    property real openTargetX: 16
    property bool openingScheduled: false
    property string expandedMetric: ""

    function positionOppositeFocusedWindow() {
        var requestedX = PanelPlacement.oppositeTargetX(
            service, root.screen.x, root.width, card.width, 16, "qsysmon")
        var margin = Math.min(16, Math.max(0, (root.width - card.width) / 2))
        var maxX = Math.max(margin, root.width - card.width - margin)
        openTargetX = Math.max(margin, Math.min(requestedX, maxX))
    }

    function showDetails(metric) {
        expandedMetric = metric
        Qt.callLater(function() {
            if (!root.visible || root.expandedMetric !== metric) return
            root.positionOppositeFocusedWindow()
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
        service.raiseCardModule("sysmon")
    }

    function showOverview() {
        expandedMetric = ""
        Qt.callLater(function() {
            if (!root.visible) return
            root.positionOppositeFocusedWindow()
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    function openFromOppositeSide() {
        if (!visible || slideIn.running || openingScheduled) return
        openingScheduled = true
        Qt.callLater(function() {
            root.openingScheduled = false
            if (!root.visible || card.width <= 0 || root.width <= 0) return
            root.positionOppositeFocusedWindow()
            root.cardX = PanelPlacement.entryX(root.openTargetX, root.width, card.width, root.screen.x, 16)
            slideIn.to = root.openTargetX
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
        to: root.openTargetX
        duration: 300
        easing.type: Easing.OutCubic
    }

    onVisibleChanged: {
        if (visible) openFromOppositeSide()
        else slideIn.stop()
    }

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("qsysmon", function() {
                return { visible: root.visible, width: card.width, x: root.cardX }
            })
        }
        if (visible) openFromOppositeSide()
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("qsysmon")
    }

    onWidthChanged: {
        if (visible && !slideIn.running && cardX !== openTargetX)
            openFromOppositeSide()
    }

    property real cpuPercent: 0
    property real memoryPercent: 0
    property real diskPercent: 0
    property string memorySummary: "Reading memory…"
    property string diskSummary: "Reading storage…"
    property string wifiSummary: "Searching for wireless interface…"
    property string previousWifiIface: ""
    property string wifiInterface: ""
    property var temperatures: []
    property var gpus: []
    property var cpuHistory: []
    property var memoryHistory: []
    property var diskHistory: []
    property var wifiRxHistory: []
    property var wifiTxHistory: []
    property real previousCpuTotal: 0
    property real previousCpuIdle: 0
    property string clockText: Qt.formatDateTime(new Date(), "hh:mm:ss")
    property real previousWifiRx: -1
    property real previousWifiTx: -1
    property var cpuCoreUsage: []
    property var previousCpuStats: ({})
    property var topCpuApps: []
    property var previousAppCpuStats: ({})
    property var memoryProcesses: []
    property real memoryTotalKiB: 1
    property real memorySwapTotalKiB: 0
    property real memorySwapUsedKiB: 0
    property var diskStats: []
    property var previousDiskStats: ({})
    property real diskFreeKiB: 0
    property var networkApps: []
    property var previousNetworkStats: ({})
    property var networkRxHistory: []
    property var networkTxHistory: []
    property real networkRxTotalBytes: 0
    property real networkTxTotalBytes: 0
    property var previousInterfaceStats: ({})
    property real previousSampleTime: 0

    function close() {
        service.qSysMonOpen = false
    }

    function appendSample(history, value) {
        var next = history.slice(-59)
        next.push(Math.max(0, Math.min(100, value)))
        return next
    }

    function appendRateSample(history, value) {
        var next = history.slice(-59)
        next.push(Math.max(0, value))
        return next
    }

    function formatGiB(kib) {
        return (Number(kib) / 1048576).toFixed(1) + " GiB"
    }

    function formatMemorySize(kib) {
        var value = Number(kib)
        if (value >= 1048576) return (value / 1048576).toFixed(1) + " GiB"
        return (value / 1024).toFixed(0) + " MiB"
    }

    function cpuCoreTemperature(coreId) {
        var target = "CPU Core " + coreId
        for (var i = 0; i < temperatures.length; i++) {
            if (temperatures[i].name === target) return temperatures[i].value
        }
        return "— °C"
    }

    function friendlyTemperatureName(sensor, label) {
        var source = sensor.toLowerCase()
        if (source === "coretemp") {
            if (label.indexOf("Package") === 0) return "CPU Package"
            var core = label.match(/Core\s+(\d+)/)
            if (core) return "CPU Core " + core[1]
            return "CPU " + label
        }
        if (source === "acpitz") {
            var zone = label.match(/(\d+)/)
            return "ACPI Zone " + (zone ? zone[1] : "")
        }
        if (source.indexOf("pch") >= 0) return "PCH Chipset"
        if (source === "asus") return "Motherboard"
        var friendlySource = sensor.replace(/_/g, " ").replace(/\b\w/g, function(ch) { return ch.toUpperCase() })
        var friendlyLabel = label.replace(/^temp/i, "Sensor ")
        return friendlySource + " · " + friendlyLabel
    }

    function drawGraph(canvas, samples, color) {
        var ctx = canvas.getContext("2d")
        ctx.clearRect(0, 0, canvas.width, canvas.height)
        if (samples.length < 2) return
        ctx.beginPath()
        ctx.lineWidth = 0.5
        ctx.strokeStyle = color
        for (var i = 0; i < samples.length; i++) {
            var x = i * canvas.width / (samples.length - 1)
            var y = canvas.height - (samples[i] / 100) * (canvas.height - 4) - 2
            if (i === 0) ctx.moveTo(x, y)
            else ctx.lineTo(x, y)
        }
        ctx.stroke()
    }

    function drawWifiGraph(canvas) {
        drawRateGraph(canvas, root.wifiRxHistory, root.wifiTxHistory)
    }

    function drawNetworkGraph(canvas) {
        drawRateGraph(canvas, root.networkRxHistory, root.networkTxHistory)
    }

    function drawRateGraph(canvas, receiveHistory, sendHistory) {
        var ctx = canvas.getContext("2d")
        ctx.clearRect(0, 0, canvas.width, canvas.height)
        var maxRate = 1
        for (var i = 0; i < receiveHistory.length; i++)
            maxRate = Math.max(maxRate, receiveHistory[i], sendHistory[i] || 0)
        function drawSeries(samples, color) {
            if (samples.length < 2) return
            ctx.beginPath()
            ctx.lineWidth = 0.5
            ctx.strokeStyle = color
            for (var j = 0; j < samples.length; j++) {
                var x = j * canvas.width / (samples.length - 1)
                var y = canvas.height - (samples[j] / maxRate) * (canvas.height - 4) - 2
                if (j === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
            }
            ctx.stroke()
        }
        drawSeries(receiveHistory, root.accentColor)
        drawSeries(sendHistory, "#70d4c4")
    }

    function formatRate(kibPerSecond) {
        if (kibPerSecond >= 1024) return (kibPerSecond / 1024).toFixed(1) + " MiB/s"
        return kibPerSecond.toFixed(0) + " KiB/s"
    }

    function formatDataSize(bytes) {
        var value = Math.max(0, Number(bytes) || 0)
        if (value >= 1073741824) return (value / 1073741824).toFixed(2) + " GiB"
        if (value >= 1048576) return (value / 1048576).toFixed(1) + " MiB"
        if (value >= 1024) return (value / 1024).toFixed(0) + " KiB"
        return value.toFixed(0) + " B"
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.clockText = Qt.formatDateTime(new Date(), "hh:mm:ss")
    }

    Process {
        id: overviewProcess
        command: ["bash", "-c", "head -n 1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; df -Pk /; for d in /sys/class/hwmon/hwmon*/temp*_input; do [ -r \"$d\" ] || continue; h=\"${d%/temp*_input}\"; b=\"${d%_input}\"; n=$(cat \"$h/name\" 2>/dev/null); l=$(cat \"${b}_label\" 2>/dev/null); [ -n \"$l\" ] || l=$(basename \"$b\"); v=$(cat \"$d\"); printf 'TEMP|%s|%s|%s\\n' \"$n\" \"$l\" \"$v\"; done; for d in /sys/class/net/*/wireless; do [ -d \"$d\" ] || continue; i=\"${d%/wireless}\"; i=\"${i##*/}\"; rx=$(cat \"/sys/class/net/$i/statistics/rx_bytes\" 2>/dev/null); tx=$(cat \"/sys/class/net/$i/statistics/tx_bytes\" 2>/dev/null); q=$(awk -v dev=\"$i:\" '$1 == dev {printf \"%d\", $3 / 70 * 100}' /proc/net/wireless); state=$(cat \"/sys/class/net/$i/operstate\" 2>/dev/null); printf 'WIFI|%s|%s|%s|%s|%s\\n' \"$i\" \"$rx\" \"$tx\" \"$q\" \"$state\"; done"]
        running: false
        stdout: StdioCollector { id: overviewOutput }
        onExited: function(exitCode) {
            if (exitCode !== 0) return
            var lines = overviewOutput.text.trim().split("\n")
            if (lines.length < 5) return

            var cpu = lines[0].trim().split(/\s+/).slice(1).map(Number)
            var total = cpu.reduce(function(sum, part) { return sum + part }, 0)
            var idle = (cpu[3] || 0) + (cpu[4] || 0)
            if (root.previousCpuTotal > 0 && total > root.previousCpuTotal) {
                var totalDelta = total - root.previousCpuTotal
                var idleDelta = idle - root.previousCpuIdle
                root.cpuPercent = Math.max(0, Math.min(100, (1 - idleDelta / totalDelta) * 100))
                root.cpuHistory = root.appendSample(root.cpuHistory, root.cpuPercent)
            }
            root.previousCpuTotal = total
            root.previousCpuIdle = idle

            var memTotalMatch = lines[1].match(/\d+/)
            var memAvailableMatch = lines[2].match(/\d+/)
            if (memTotalMatch && memAvailableMatch) {
                var memTotal = Number(memTotalMatch[0])
                var memUsed = memTotal - Number(memAvailableMatch[0])
                if (memTotal > 0) {
                    root.memoryPercent = memUsed * 100 / memTotal
                    root.memorySummary = root.formatGiB(memUsed) + " / " + root.formatGiB(memTotal)
                    root.memoryHistory = root.appendSample(root.memoryHistory, root.memoryPercent)
                }
            }

            var disk = lines[4].trim().split(/\s+/)
            if (disk.length >= 5) {
                root.diskPercent = Number(disk[4].replace("%", "")) || 0
                root.diskSummary = root.formatGiB(disk[2]) + " / " + root.formatGiB(disk[1])
                root.diskHistory = root.appendSample(root.diskHistory, root.diskPercent)
            }

            var tempList = []
            var foundWifi = false
            for (var lineIndex = 5; lineIndex < lines.length; lineIndex++) {
                var fields = lines[lineIndex].split("|")
                if (fields[0] === "TEMP" && fields.length >= 4) {
                    var temperature = Number(fields[3]) / 1000
                    if (isFinite(temperature) && temperature > -40 && temperature < 150)
                        tempList.push({ name: root.friendlyTemperatureName(fields[1], fields[2]), value: temperature.toFixed(1) + " °C" })
                } else if (fields[0] === "WIFI" && fields.length >= 6) {
                    foundWifi = true
                    var iface = fields[1]
                    var rxBytes = Number(fields[2])
                    var txBytes = Number(fields[3])
                    var quality = Number(fields[4])
                    var state = fields[5] || "unknown"
                    root.wifiInterface = iface
                    if (root.previousWifiIface === iface && root.previousWifiRx >= 0 && rxBytes >= root.previousWifiRx) {
                        root.wifiRxHistory = root.appendRateSample(root.wifiRxHistory, (rxBytes - root.previousWifiRx) / 1024)
                        root.wifiTxHistory = root.appendRateSample(root.wifiTxHistory, (txBytes - root.previousWifiTx) / 1024)
                    } else {
                        root.wifiRxHistory = []
                        root.wifiTxHistory = []
                    }
                    root.previousWifiIface = iface
                    root.previousWifiRx = rxBytes
                    root.previousWifiTx = txBytes
                    root.wifiSummary = iface + " · " + state + " · signal " + (isFinite(quality) ? quality : 0) + "%"
                }
            }
            root.temperatures = tempList
            root.gpus = data.gpus || []
            if (!foundWifi) {
                root.wifiInterface = ""
                root.wifiSummary = "No wireless interface detected"
                root.previousWifiIface = ""
                root.previousWifiRx = -1
                root.previousWifiTx = -1
                root.wifiRxHistory = []
                root.wifiTxHistory = []
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && !overviewProcess.running
        onTriggered: overviewProcess.running = true
    }

    Process {
        id: detailProcess
        command: ["/usr/bin/python3", String(Qt.resolvedUrl("QSysMonSampler.py")).replace("file://", "")]
        running: false
        stdout: StdioCollector { id: detailOutput }
        onExited: function(exitCode) {
            if (exitCode !== 0) return
            var data
            try {
                data = JSON.parse(detailOutput.text)
            } catch (error) {
                return
            }

            var now = Date.now()
            var elapsed = root.previousSampleTime > 0 ? Math.max(0.1, (now - root.previousSampleTime) / 1000) : 1
            root.previousSampleTime = now
            var nextCpuStats = ({})
            var nextCores = []
            var systemTickDelta = 0
            for (var i = 0; i < data.cpu.length; i++) {
                var core = data.cpu[i]
                var oldCore = root.previousCpuStats[core.name]
                var corePercent = 0
                if (oldCore && core.total > oldCore.total) {
                    var deltaTotal = core.total - oldCore.total
                    var deltaIdle = core.idle - oldCore.idle
                    systemTickDelta += deltaTotal
                    corePercent = Math.max(0, Math.min(100, (1 - deltaIdle / deltaTotal) * 100))
                }
                var coreHistory = root.appendSample(oldCore ? oldCore.history : [], corePercent)
                nextCores.push({ name: core.name, coreId: core.coreId, percent: corePercent, history: coreHistory })
                nextCpuStats[core.name] = { total: core.total, idle: core.idle, history: coreHistory }
            }
            root.previousCpuStats = nextCpuStats
            root.cpuCoreUsage = nextCores

            var nextAppCpuStats = ({})
            var nextCpuApps = []
            var sampledApps = data.processes || []
            for (var appIndex = 0; appIndex < sampledApps.length; appIndex++) {
                var app = sampledApps[appIndex]
                var oldAppTicks = root.previousAppCpuStats[app.name]
                var appTickDelta = oldAppTicks !== undefined && app.cpuTicks >= oldAppTicks
                    ? app.cpuTicks - oldAppTicks : 0
                nextAppCpuStats[app.name] = Number(app.cpuTicks) || 0
                nextCpuApps.push({
                    name: app.name,
                    percent: systemTickDelta > 0 ? appTickDelta * 100 / systemTickDelta : 0
                })
            }
            root.previousAppCpuStats = nextAppCpuStats
            nextCpuApps.sort(function(a, b) { return b.percent - a.percent })
            root.topCpuApps = nextCpuApps.slice(0, 5)

            root.memoryProcesses = (data.processes || []).filter(function(app) {
                return Number(app.rssKiB) > 25 * 1024
            })
            root.memoryTotalKiB = Math.max(1, Number(data.memory.totalKiB) || 1)
            root.memorySwapTotalKiB = Math.max(0, Number(data.memory.swapTotalKiB) || 0)
            root.memorySwapUsedKiB = Math.max(0, Number(data.memory.swapUsedKiB) || 0)
            root.diskFreeKiB = Math.max(0, Number(data.filesystem.freeKiB) || 0)

            var nextDiskStats = ({})
            var nextDisks = []
            var previousDisks = root.previousDiskStats
            for (var diskIndex = 0; diskIndex < data.disks.length; diskIndex++) {
                var disk = data.disks[diskIndex]
                var oldDisk = previousDisks[disk.name]
                var readRate = 0, writeRate = 0, readOps = 0, writeOps = 0, busy = 0
                if (oldDisk) {
                    readRate = Math.max(0, (disk.readSectors - oldDisk.readSectors) * 0.5 / elapsed)
                    writeRate = Math.max(0, (disk.writeSectors - oldDisk.writeSectors) * 0.5 / elapsed)
                    readOps = Math.max(0, (disk.reads - oldDisk.reads) / elapsed)
                    writeOps = Math.max(0, (disk.writes - oldDisk.writes) / elapsed)
                    busy = Math.max(0, Math.min(100, (disk.ioMs - oldDisk.ioMs) / (elapsed * 10)))
                }
                nextDisks.push({ name: disk.name, readRate: readRate, writeRate: writeRate,
                    readOps: readOps, writeOps: writeOps, busy: busy })
                nextDiskStats[disk.name] = disk
            }
            root.diskStats = nextDisks
            root.previousDiskStats = nextDiskStats

            var nextNetworkStats = ({})
            var networkByApp = ({})
            for (var netIndex = 0; netIndex < data.network.length; netIndex++) {
                var net = data.network[netIndex]
                var oldNet = root.previousNetworkStats[net.pid]
                var rxDelta = oldNet && net.rxBytes >= oldNet.rxBytes ? net.rxBytes - oldNet.rxBytes : 0
                var txDelta = oldNet && net.txBytes >= oldNet.txBytes ? net.txBytes - oldNet.txBytes : 0
                var rxRate = rxDelta / elapsed
                var txRate = txDelta / elapsed
                nextNetworkStats[net.pid] = { rxBytes: net.rxBytes, txBytes: net.txBytes }
                if (!networkByApp[net.name]) networkByApp[net.name] = { name: net.name, rxRate: 0, txRate: 0, connections: 0 }
                networkByApp[net.name].rxRate += rxRate
                networkByApp[net.name].txRate += txRate
                networkByApp[net.name].connections += net.connections
            }
            root.previousNetworkStats = nextNetworkStats
            var nextNetworkApps = Object.keys(networkByApp).map(function(name) { return networkByApp[name] })
                .filter(function(app) { return app.rxRate > 0 || app.txRate > 0 })
            nextNetworkApps.sort(function(a, b) { return (b.rxRate + b.txRate) - (a.rxRate + a.txRate) })
            root.networkApps = nextNetworkApps.slice(0, 24)

            var nextInterfaceStats = ({})
            var globalRxDelta = 0, globalTxDelta = 0
            var interfaces = data.networkInterfaces || []
            for (var interfaceIndex = 0; interfaceIndex < interfaces.length; interfaceIndex++) {
                var iface = interfaces[interfaceIndex]
                var oldIface = root.previousInterfaceStats[iface.name]
                if (oldIface) {
                    if (iface.rxBytes >= oldIface.rxBytes) globalRxDelta += iface.rxBytes - oldIface.rxBytes
                    if (iface.txBytes >= oldIface.txBytes) globalTxDelta += iface.txBytes - oldIface.txBytes
                }
                nextInterfaceStats[iface.name] = { rxBytes: iface.rxBytes, txBytes: iface.txBytes }
            }
            root.previousInterfaceStats = nextInterfaceStats
            root.networkRxTotalBytes += globalRxDelta
            root.networkTxTotalBytes += globalTxDelta
            root.networkRxHistory = root.appendRateSample(root.networkRxHistory, globalRxDelta / elapsed / 1024)
            root.networkTxHistory = root.appendRateSample(root.networkTxHistory, globalTxDelta / elapsed / 1024)
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.expandedMetric !== "" && !detailProcess.running
        onTriggered: detailProcess.running = true
    }

    Item {
        anchors.fill: parent

        Rectangle {
            id: card
            width: Math.max(0, Math.min(372, root.width - 32))
            height: Math.max(0, Math.min(
                content.implicitHeight + (root.expandedMetric === "Memory" ? 114 : 32),
                root.height - 64
            ))
            x: root.cardX
            y: (parent.height - height) / 2
            opacity: 0.92
            radius: 14
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1
            MouseArea {
                anchors.fill: parent
                onPressed: root.service.raiseCardModule("sysmon")
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onPressedChanged: {
                    if (pressed) root.service.raiseCardModule("sysmon")
                }
            }

            ScrollView {
                z: 1
                anchors {
                    fill: parent
                    leftMargin: 16
                    rightMargin: 16
                    topMargin: 16
                    bottomMargin: root.expandedMetric === "Memory" ? 98 : 16
                }
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    id: content
                    width: parent.width
                    spacing: 12

                RowLayout {
                    id: headerRow
                    Layout.fillWidth: true
                    Layout.rightMargin: 44
                    spacing: 1
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: Math.max(0, content.width
                            - (root.expandedMetric === "" ? 37 : 230))
                        spacing: -2
                        Text {
                            Layout.fillWidth: true
                            text: root.expandedMetric === "" ? "QSysMon" : root.expandedMetric + " details"
                            color: "#e2e8f0"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: root.expandedMetric === "" ? 17 : 10
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.expandedMetric === "" ? root.clockText : root.clockText.slice(0, 5)
                            color: "#e2e8f0"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: root.expandedMetric === "" ? 17 : 10
                            elide: Text.ElideRight
                        }
                    }
                    Repeater {
                        model: [
                            { key: "CPU", icon: "󰍛" },
                            { key: "Memory", icon: "▦" },
                            { key: "Disk", icon: "" },
                            { key: "Network", icon: "󰌘" }
                        ]
                        delegate: ShellButton {
                            required property var modelData
                            visible: root.expandedMetric !== ""
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 28
                            padding: 0
                            text: modelData.icon
                            font.pixelSize: 22
                            selected: root.expandedMetric === modelData.key
                            onClicked: root.showDetails(modelData.key)
                            ShellToolTip {
                                parent: parent
                                visible: parent.hovered
                                text: modelData.key
                            }
                        }
                    }
                    ShellButton {
                        id: overviewButton
                        visible: root.expandedMetric !== ""
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 28
                        padding: 0
                        Layout.leftMargin: 4
                        text: "←"
                        font.pixelSize: 18
                        onClicked: root.showOverview()
                        ShellToolTip {
                            parent: overviewButton
                            visible: overviewButton.hovered
                            text: "Overview"
                        }
                    }
                    Item { Layout.preferredWidth: 20 }
                }

                Repeater {
                    model: [
                        { key: "CPU", name: "CPU" },
                        { key: "Memory", name: "Memory" },
                        { key: "Disk", name: "Disk / Storage" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        visible: root.expandedMetric === ""
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        radius: 8
                        color: "#161d2a"
                        border.color: "#2b364a"

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: root.showDetails(modelData.key)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 14

                            ColumnLayout {
                                Layout.preferredWidth: 145
                                spacing: 5
                                Text {
                                    text: modelData.name
                                    color: root.accentColor
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 13
                                }
                                Text {
                                    text: modelData.key === "CPU"
                                        ? root.cpuPercent.toFixed(1) + "%"
                                        : (modelData.key === "Memory"
                                            ? root.memorySummary + "  ·  " + root.memoryPercent.toFixed(1) + "%"
                                            : root.diskSummary + "  ·  " + root.diskPercent.toFixed(1) + "%")
                                    color: root.accentColor
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Canvas {
                                id: graph
                                property var samples: modelData.key === "CPU"
                                    ? root.cpuHistory
                                    : (modelData.key === "Memory" ? root.memoryHistory : root.diskHistory)
                                property color lineColor: root.accentColor
                                Layout.preferredWidth: 110
                                Layout.preferredHeight: 42
                                Layout.alignment: Qt.AlignVCenter
                                onSamplesChanged: requestPaint()
                                onLineColorChanged: requestPaint()
                                onPaint: root.drawGraph(graph, samples, lineColor)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: root.expandedMetric === ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 88
                    radius: 8
                    color: "#161d2a"
                    border.color: "#2b364a"
                    TapHandler {
                        acceptedButtons: Qt.LeftButton
                        onTapped: root.showDetails("Network")
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 14
                        ColumnLayout {
                            Layout.preferredWidth: 145
                            spacing: 5
                            Text { text: "Wireless Network"; color: "#70d4c4"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 13 }
                            Text {
                                text: root.wifiInterface.length > 0
                                    ? root.wifiSummary + "\n↓ " + root.formatRate(root.wifiRxHistory.length ? root.wifiRxHistory[root.wifiRxHistory.length - 1] : 0)
                                        + "   ↑ " + root.formatRate(root.wifiTxHistory.length ? root.wifiTxHistory[root.wifiTxHistory.length - 1] : 0)
                                    : root.wifiSummary
                                color: "#dce5f2"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }
                        Canvas {
                            id: wifiGraph
                            Layout.preferredWidth: 110
                            Layout.preferredHeight: 42
                            Layout.alignment: Qt.AlignVCenter
                            onPaint: root.drawWifiGraph(wifiGraph)
                            Connections {
                                target: root
                                function onWifiRxHistoryChanged() { wifiGraph.requestPaint() }
                                function onWifiTxHistoryChanged() { wifiGraph.requestPaint() }
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: root.expandedMetric === "" && root.gpus.length > 0
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: root.gpus.length > 1 ? "GPUs" : "GPU"
                        color: "#c4ccda"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: root.gpus
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: 6
                            color: "#161d2a"
                            border.color: "#2b364a"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    color: "#94a3b8"
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.utilization === null || modelData.utilization === undefined
                                        ? "—%"
                                        : Number(modelData.utilization).toFixed(0) + "%"
                                    color: root.accentColor
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 11
                                }
                                Text {
                                    visible: modelData.memoryTotalMiB !== null && modelData.memoryTotalMiB !== undefined
                                    text: Number(modelData.memoryUsedMiB || 0).toFixed(0) + " / " + Number(modelData.memoryTotalMiB).toFixed(0) + " MiB"
                                    color: "#70d4c4"
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: root.expandedMetric === "" && root.gpus.length === 0
                    Layout.fillWidth: true
                    text: "No GPU telemetry available"
                    color: "#728097"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 10
                }

                ColumnLayout {
                    visible: root.expandedMetric === "" && root.temperatures.length > 0
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        text: "Temperature sensors"
                        color: "#c4ccda"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 6
                        rowSpacing: 6
                        Repeater {
                            model: root.temperatures
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: 6
                                color: "#161d2a"
                                border.color: "#2b364a"
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name
                                        color: "#94a3b8"
                                        font.family: "JetBrainsMono Nerd Font Mono"
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.value
                                        color: "#f0dd89"
                                        font.family: "JetBrainsMono Nerd Font Mono"
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: root.expandedMetric === "CPU"
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        text: "Top 5 apps by CPU share · total machine capacity"
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                    }
                    Repeater {
                        model: root.topCpuApps
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: modelData.name
                                color: "#dce5f2"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                Layout.preferredWidth: 92
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 5
                                radius: 3
                                color: "#0c111a"
                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(100, modelData.percent)) / 100
                                    height: parent.height
                                    radius: 3
                                    color: root.accentColor
                                }
                            }
                            Text {
                                text: modelData.percent.toFixed(1) + "%"
                                color: root.accentColor
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 10
                                horizontalAlignment: Text.AlignRight
                                Layout.preferredWidth: 48
                            }
                        }
                    }
                    Text {
                        visible: root.topCpuApps.length === 0
                        text: "Collecting app CPU usage…"
                        color: "#64748b"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 10
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.cpuCoreUsage.length + " logical processors · per-core live utilization"
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(1, Math.min(8, Math.floor((card.width - 72) / 190)))
                        columnSpacing: 10
                        rowSpacing: 10
                        Repeater {
                            model: root.cpuCoreUsage
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 90
                                radius: 8
                                color: "#161d2a"
                                border.color: "#2b364a"
                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: modelData.name; color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 13 }
                                        Item { Layout.fillWidth: true }
                                        Text { text: root.cpuCoreTemperature(modelData.coreId); color: "#f0dd89"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 10 }
                                        Text { text: modelData.percent.toFixed(1) + "%"; color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 13 }
                                    }
                                    Canvas {
                                        id: coreGraph
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        property var samples: modelData.history
                                        property color lineColor: root.accentColor
                                        onSamplesChanged: requestPaint()
                                        onPaint: root.drawGraph(coreGraph, samples, lineColor)
                                    }
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: root.expandedMetric === "Memory"
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: "Apps over 25 MiB resident memory · " + root.memorySummary
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                    }
                    Repeater {
                        model: root.memoryProcesses
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 12
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: modelData.name; color: "#dce5f2"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: modelData.processCount + " process" + (modelData.processCount === 1 ? "" : "es"); color: "#64748b"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 9 }
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 5
                                    radius: 3
                                    color: "#161d2a"
                                    Rectangle { width: parent.width * modelData.rssKiB / root.memoryTotalKiB; height: parent.height; radius: 3; color: root.accentColor }
                                }
                            }
                            Text { text: root.formatMemorySize(modelData.rssKiB) + " · " + (100 * modelData.rssKiB / root.memoryTotalKiB).toFixed(1) + "%"; color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 10; Layout.preferredWidth: 112; horizontalAlignment: Text.AlignRight }
                        }
                    }
                    Text { visible: root.memoryProcesses.length === 0; text: "No apps are using more than 25 MiB of resident memory."; color: "#94a3b8"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 11 }
                }

                ColumnLayout {
                    visible: root.expandedMetric === "Disk"
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "Filesystem /: " + root.diskSummary + " · " + root.diskPercent.toFixed(1) + "% used · " + root.formatMemorySize(root.diskFreeKiB) + " free"
                        color: root.accentColor
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Physical device counters · throughput and I/O operations per second"
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }
                    Repeater {
                        model: root.diskStats
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 78
                            radius: 8
                            color: "#161d2a"
                            border.color: "#2b364a"
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: modelData.name; color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 12 }
                                    Item { Layout.fillWidth: true }
                                    Text { text: "busy " + modelData.busy.toFixed(0) + "%"; color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 9 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    Text { text: "↓ " + root.formatRate(modelData.readRate); color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 10; Layout.fillWidth: true }
                                    Text { text: "↑ " + root.formatRate(modelData.writeRate); color: "#dce5f2"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 10; Layout.fillWidth: true }
                                    Text { text: "R " + modelData.readOps.toFixed(0) + " /s · W " + modelData.writeOps.toFixed(0) + " /s"; color: "#94a3b8"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 9; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                                }
                            }
                        }
                    }
                    Text { visible: root.diskStats.length === 0; text: "No physical disk counters available."; color: "#94a3b8"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 11 }
                }

                ColumnLayout {
                    visible: root.expandedMetric === "Network"
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "Network traffic · all non-loopback interfaces"
                        color: "#70d4c4"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Receive/send rates cover all interfaces; the list shows apps with traffic in the latest sample."
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "↓ Received total · " + root.formatDataSize(root.networkRxTotalBytes)
                            color: root.accentColor
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                        }
                        Text {
                            text: "↑ Sent total · " + root.formatDataSize(root.networkTxTotalBytes)
                            color: "#70d4c4"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "↓ " + root.formatRate(root.networkRxHistory.length ? root.networkRxHistory[root.networkRxHistory.length - 1] : 0)
                            color: root.accentColor
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "↑ " + root.formatRate(root.networkTxHistory.length ? root.networkTxHistory[root.networkTxHistory.length - 1] : 0)
                            color: "#70d4c4"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                        }
                    }
                    Canvas {
                        id: networkGraph
                        Layout.fillWidth: true
                        Layout.preferredHeight: 72
                        onPaint: root.drawNetworkGraph(networkGraph)
                        Connections {
                            target: root
                            function onNetworkRxHistoryChanged() { networkGraph.requestPaint() }
                            function onNetworkTxHistoryChanged() { networkGraph.requestPaint() }
                        }
                    }
                    Text {
                        text: "Active TCP applications by current usage"
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                    }
                    Repeater {
                        model: root.networkApps
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 60
                            radius: 8
                            color: "#161d2a"
                            border.color: "#2b364a"
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: modelData.name; color: "#dce5f2"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                    Text { text: modelData.connections + " TCP"; color: "#64748b"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 9 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "↓ " + root.formatRate(modelData.rxRate / 1024); color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 10; Layout.fillWidth: true }
                                    Text { text: "↑ " + root.formatRate(modelData.txRate / 1024); color: "#70d4c4"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 10; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                                }
                            }
                        }
                    }
                    Text { visible: root.networkApps.length === 0; text: "No active TCP apps transferring data in the latest sample."; color: "#94a3b8"; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 11 }
                }
            }
            }

            CardCloseButton {
                id: closeButton
                onClicked: root.close()
            }

            Rectangle {
                visible: root.expandedMetric === "Memory"
                z: 2
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 16
                height: 66
                radius: 8
                color: "#161d2a"
                border.color: "#2b364a"
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Swap"; color: root.accentColor; font.family: "JetBrainsMono Nerd Font Mono"; font.pixelSize: 11 }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.memorySwapTotalKiB > 0
                                ? root.formatMemorySize(root.memorySwapUsedKiB) + " / " + root.formatMemorySize(root.memorySwapTotalKiB)
                                : "Not configured"
                            color: "#dce5f2"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                        radius: 3
                        color: "#0c111a"
                        Rectangle {
                            width: root.memorySwapTotalKiB > 0
                                ? parent.width * Math.max(0, Math.min(1, root.memorySwapUsedKiB / root.memorySwapTotalKiB))
                                : 0
                            height: parent.height
                            radius: 3
                            color: root.accentColor
                        }
                    }
                    Text {
                        visible: root.memorySwapTotalKiB > 0
                        text: root.formatMemorySize(Math.max(0, root.memorySwapTotalKiB - root.memorySwapUsedKiB)) + " free"
                        color: "#94a3b8"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 9
                    }
                }
            }
        }
    }

}
