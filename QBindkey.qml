import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root

    property var service: null
    property bool panelOpen: false
    readonly property bool capturing: editingEntry !== null
    signal closeRequested()

    screen: Quickshell.screens[0]
    visible: panelOpen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: (service && service.raisedCardModule === "qbindkey") ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "qscrollite-qbindkey"
    WlrLayershell.keyboardFocus: (panelOpen && capturing) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { Region { item: card } }

    property real cardX: -420
    property real openTargetX: 12

    // ── Keybind data model ──
    property string rawConfigText: ""
    property var hyprlandBinds: []
    property var bindEntries: []
    property string activeFilter: "all"

    // ── Edit / Key capture / Conflict state ──
    property var editingEntry: null
    property var conflictEntry: null
    property string pendingNewKeys: ""
    property string captureNotice: ""
    property bool modSuper: false
    property bool modCtrl: false
    property bool modAlt: false
    property bool modShift: false

    // The IPC targets that QScrollite exposes, with their expected actions and labels
    readonly property var qscrolliteTargets: [
        { target: "switcher",      action: "open",         label: "App Switcher" },
        { target: "appmenu",       action: "open",         label: "App Menu" },
        { target: "gdictcalc",     action: "open",         label: "GDictCalc" },
        { target: "qsysmon",       action: "open",         label: "QSysMon" },
        { target: "qnote",         action: "toggle",       label: "QNote" },
        { target: "qgoogle",       action: "toggle",       label: "QGoogle" },
        { target: "clipboard",     action: "toggle",       label: "Clipboard" },
        { target: "qtextpicker",   action: "toggle",       label: "QTextPicker" },
        { target: "colorpicker",   action: "pick",         label: "Color Picker" },
        { target: "calendar",      action: "toggle",       label: "Calendar" },
        { target: "notifications", action: "toggleCenter", label: "Notifications" },
        { target: "wallpaper",     action: "open",         label: "Wallpaper" },
        { target: "qbindkey",      action: "toggle",       label: "QBindkey" },
    ]

    // ── Status badge colors ──
    readonly property color matchedColor:    "#69db9a"
    readonly property color unmatchedColor:  "#f0dd89"
    readonly property color conflictColor:   "#ff6b81"
    readonly property color unassignedColor: "#8092ab"

    function statusColor(status) {
        if (status === "matched")    return matchedColor
        if (status === "unmatched")  return unmatchedColor
        if (status === "conflict")   return conflictColor
        return unassignedColor
    }

    function statusIcon(status) {
        if (status === "matched")    return "󰄬"
        if (status === "unmatched")  return "󰋗"
        if (status === "conflict")   return "󱈸"
        return "󰜺"
    }

    // ── Parse hyprland.lua for keybinds ──
    function parseHyprlandConfig(text) {
        rawConfigText = text
        var binds = []
        var lines = text.split("\n")
        // Match: hl.bind(mainMod .. " + X", hl.dsp.exec_cmd("..."))
        // Also: hl.bind("XF86...", hl.dsp.exec_cmd("..."))
        var bindRe = /hl\.bind\(\s*(?:mainMod\s*\.\.\s*"([^"]+)"|"([^"]+)")\s*,\s*hl\.dsp\.exec_cmd\(\s*"([^"]+)"\s*\)/
        // Match non-exec dispatchers: hl.bind(mainMod .. " + Q", hl.dsp.window.close())
        var dispatchRe = /hl\.bind\(\s*(?:mainMod\s*\.\.\s*"([^"]+)"|"([^"]+)")\s*,\s*hl\.dsp\.([\w.]+)\(/

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (line.startsWith("--")) continue

            var m = line.match(bindRe)
            if (m) {
                var modKey = m[1] ? ("SUPER" + m[1]) : m[2]
                var cmd = m[3]
                // Check if it's a qs ipc call
                var ipcMatch = cmd.match(/qs\s+ipc\s+call\s+(\S+)\s+(\S+)/)
                binds.push({
                    lineIndex: i,
                    keys: modKey.replace(/\s*\+\s*/g, " + ").replace(/^\s+/, ""),
                    command: cmd,
                    isQsIpc: !!ipcMatch,
                    ipcTarget: ipcMatch ? ipcMatch[1] : "",
                    ipcAction: ipcMatch ? ipcMatch[2] : "",
                    dispatcher: "exec_cmd",
                })
                continue
            }

            var dm = line.match(dispatchRe)
            if (dm) {
                var modKey2 = dm[1] ? ("SUPER" + dm[1]) : dm[2]
                var disp = dm[3]
                binds.push({
                    lineIndex: i,
                    keys: modKey2.replace(/\s*\+\s*/g, " + ").replace(/^\s+/, ""),
                    command: disp,
                    isQsIpc: false,
                    ipcTarget: "",
                    ipcAction: "",
                    dispatcher: disp,
                })
            }
        }
        hyprlandBinds = binds
        buildEntries()
    }

    function normalizeKeys(keysStr) {
        var parts = String(keysStr || "").split("+").map(function(p) { return p.trim().toUpperCase() }).filter(function(p) { return p.length > 0 })
        if (parts.length <= 1) return parts.join(" + ")
        var key = parts.pop()
        parts.sort()
        parts.push(key)
        return parts.join(" + ")
    }

    function buildEntries() {
        var entries = []
        var targetMap = {}  // ipcTarget → [bind, ...]
        var keyMap = {}     // normalizedKeys → [bind, ...]

        // Index hyprland binds by IPC target and by normalized key combo
        for (var i = 0; i < hyprlandBinds.length; i++) {
            var hb = hyprlandBinds[i]
            var normKey = normalizeKeys(hb.keys)
            if (!keyMap[normKey]) keyMap[normKey] = []
            keyMap[normKey].push(hb)

            if (hb.isQsIpc) {
                if (!targetMap[hb.ipcTarget]) targetMap[hb.ipcTarget] = []
                targetMap[hb.ipcTarget].push(hb)
            }
        }

        // Build entries for each QScrollite target
        for (var j = 0; j < qscrolliteTargets.length; j++) {
            var qt = qscrolliteTargets[j]
            var binds = targetMap[qt.target] || []
            var status = "unassigned"
            var conflictReason = ""

            if (binds.length === 0) {
                status = "unassigned"
            } else if (binds.length > 1) {
                status = "conflict"
                conflictReason = "multiple bindings for target"
            } else {
                var norm = normalizeKeys(binds[0].keys)
                if (keyMap[norm] && keyMap[norm].length > 1) {
                    status = "conflict"
                    conflictReason = "key combo bound " + keyMap[norm].length + "×"
                } else if (binds[0].ipcAction === qt.action) {
                    status = "matched"
                } else {
                    status = "unmatched"
                }
            }

            entries.push({
                label: qt.label,
                target: qt.target,
                action: qt.action,
                lineIndex: binds.length > 0 ? binds[0].lineIndex : -1,
                keys: binds.length > 0 ? binds[0].keys : "—",
                extraKeyCount: Math.max(0, binds.length - 1),
                boundAction: binds.length > 0 ? binds[0].ipcAction : "",
                status: status,
                conflictReason: conflictReason,
                isQScrollite: true,
            })

            // Remove from map so we know what's left over
            delete targetMap[qt.target]
        }

        // Add unmatched hyprland qs ipc binds (targets not in QScrollite)
        var unmatchedTargets = Object.keys(targetMap)
        for (var k = 0; k < unmatchedTargets.length; k++) {
            var t = unmatchedTargets[k]
            var ub = targetMap[t]
            for (var l = 0; l < ub.length; l++) {
                var uNorm = normalizeKeys(ub[l].keys)
                var uConflict = keyMap[uNorm] && keyMap[uNorm].length > 1
                entries.push({
                    label: t,
                    target: t,
                    action: ub[l].ipcAction,
                    lineIndex: ub[l].lineIndex,
                    keys: ub[l].keys,
                    extraKeyCount: 0,
                    boundAction: ub[l].ipcAction,
                    status: uConflict ? "conflict" : "unmatched",
                    conflictReason: uConflict ? ("key combo bound " + keyMap[uNorm].length + "×") : "",
                    isQScrollite: false,
                })
            }
        }

        // Add non-IPC hyprland binds
        for (var n = 0; n < hyprlandBinds.length; n++) {
            var nb = hyprlandBinds[n]
            if (!nb.isQsIpc) {
                var nNorm = normalizeKeys(nb.keys)
                var nConflict = keyMap[nNorm] && keyMap[nNorm].length > 1
                entries.push({
                    label: nb.command,
                    target: "",
                    action: "",
                    lineIndex: nb.lineIndex,
                    keys: nb.keys,
                    extraKeyCount: 0,
                    boundAction: "",
                    status: nConflict ? "conflict" : "matched",
                    conflictReason: nConflict ? ("key combo bound " + keyMap[nNorm].length + "×") : "",
                    isQScrollite: false,
                })
            }
        }

        bindEntries = entries
    }

    function filteredEntries() {
        if (activeFilter === "all") return bindEntries
        var result = []
        for (var i = 0; i < bindEntries.length; i++) {
            if (bindEntries[i].status === activeFilter) result.push(bindEntries[i])
        }
        return result
    }

    // ── Counts ──
    function countByStatus(status) {
        var c = 0
        for (var i = 0; i < bindEntries.length; i++) {
            if (bindEntries[i].status === status) c++
        }
        return c
    }

    // ── Edit / Key capture / Conflict resolution ──
    function startEditing(entry) {
        editingEntry = entry
        conflictEntry = null
        pendingNewKeys = ""
        captureNotice = ""
        modSuper = false
        modCtrl = false
        modAlt = false
        modShift = false
        keyCaptureFocus.forceActiveFocus()
    }

    function cancelEditing() {
        editingEntry = null
        conflictEntry = null
        pendingNewKeys = ""
        captureNotice = ""
        modSuper = false
        modCtrl = false
        modAlt = false
        modShift = false
    }

    function isModifierOnlyKey(key) {
        return key === Qt.Key_Shift || key === Qt.Key_Control || key === Qt.Key_Alt ||
               key === Qt.Key_AltGr || key === Qt.Key_Meta || key === Qt.Key_Super_L ||
               key === Qt.Key_Super_R || key === Qt.Key_CapsLock || key === Qt.Key_NumLock
    }

    function qtKeyToHyprlandKey(event) {
        var k = event.key
        var special = {}
        special[Qt.Key_Return] = "Return"
        special[Qt.Key_Enter] = "Return"
        special[Qt.Key_Space] = "Space"
        special[Qt.Key_Tab] = "Tab"
        special[Qt.Key_Backtab] = "Tab"
        special[Qt.Key_Backspace] = "BackSpace"
        special[Qt.Key_Delete] = "Delete"
        special[Qt.Key_Insert] = "Insert"
        special[Qt.Key_Home] = "Home"
        special[Qt.Key_End] = "End"
        special[Qt.Key_PageUp] = "Prior"
        special[Qt.Key_PageDown] = "Next"
        special[Qt.Key_Left] = "left"
        special[Qt.Key_Right] = "right"
        special[Qt.Key_Up] = "up"
        special[Qt.Key_Down] = "down"
        special[Qt.Key_Slash] = "slash"
        special[Qt.Key_Question] = "slash"
        special[Qt.Key_Backslash] = "backslash"
        special[Qt.Key_Comma] = "comma"
        special[Qt.Key_Period] = "period"
        special[Qt.Key_Semicolon] = "semicolon"
        special[Qt.Key_Apostrophe] = "apostrophe"
        special[Qt.Key_BracketLeft] = "bracketleft"
        special[Qt.Key_BracketRight] = "bracketright"
        special[Qt.Key_Minus] = "minus"
        special[Qt.Key_Equal] = "equal"
        special[Qt.Key_QuoteLeft] = "grave"
        special[Qt.Key_Print] = "Print"

        if (special[k] !== undefined) return special[k]
        if (k >= Qt.Key_F1 && k <= Qt.Key_F12) return "F" + (k - Qt.Key_F1 + 1)
        if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(k)
        if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k)

        var txt = (event.text || "").trim()
        if (txt.length === 1 && txt.charCodeAt(0) >= 33 && txt.charCodeAt(0) <= 126) {
            return txt.toUpperCase()
        }
        return ""
    }

    function eventToCombo(event) {
        var keyName = qtKeyToHyprlandKey(event)
        if (!keyName) return ""

        var mods = []
        if ((event.modifiers & Qt.MetaModifier) || modSuper) mods.push("SUPER")
        if ((event.modifiers & Qt.ControlModifier) || modCtrl) mods.push("CTRL")
        if ((event.modifiers & Qt.AltModifier) || modAlt) mods.push("ALT")
        if ((event.modifiers & Qt.ShiftModifier) || modShift) mods.push("SHIFT")

        mods.push(keyName)
        return mods.join(" + ")
    }

    function findConflictingBind(combo, excludeLineIndexA, excludeLineIndexB) {
        var targetNorm = normalizeKeys(combo)
        for (var i = 0; i < hyprlandBinds.length; i++) {
            var hb = hyprlandBinds[i]
            if (hb.lineIndex === excludeLineIndexA || hb.lineIndex === excludeLineIndexB) continue
            if (normalizeKeys(hb.keys) === targetNorm) return hb
        }
        return null
    }

    function labelForBind(hb) {
        if (!hb) return ""
        if (hb.isQsIpc) {
            for (var i = 0; i < qscrolliteTargets.length; i++) {
                if (qscrolliteTargets[i].target === hb.ipcTarget) return qscrolliteTargets[i].label
            }
            return hb.ipcTarget
        }
        return hb.command
    }

    function handleCapturedKey(combo) {
        if (!combo || !editingEntry) return
        captureNotice = ""

        if (conflictEntry === null) {
            var conflict = findConflictingBind(combo, editingEntry.lineIndex, -1)
            if (conflict) {
                pendingNewKeys = combo
                conflictEntry = {
                    label: labelForBind(conflict),
                    lineIndex: conflict.lineIndex,
                    keys: conflict.keys,
                    target: conflict.ipcTarget,
                    action: conflict.ipcAction,
                    isQScrollite: conflict.isQsIpc,
                }
                modSuper = false; modCtrl = false; modAlt = false; modShift = false
                keyCaptureFocus.forceActiveFocus()
                return
            }
            applyKeybindChanges([{ entry: editingEntry, newKeys: combo }], -1)
        } else {
            var secondConflict = findConflictingBind(combo, editingEntry.lineIndex, conflictEntry.lineIndex)
            if (secondConflict) {
                captureNotice = combo + " also conflicts with " + labelForBind(secondConflict)
                return
            }
            applyKeybindChanges([
                { entry: editingEntry, newKeys: pendingNewKeys },
                { entry: conflictEntry, newKeys: combo }
            ], -1)
        }
    }

    function formatLuaBindArg(combo) {
        if (combo.indexOf("SUPER + ") === 0) {
            var rest = combo.slice("SUPER".length) // starts with " + ..."
            return "mainMod .. \"" + rest + "\""
        }
        return "\"" + combo + "\""
    }

    function replaceBindFirstArg(line, newLuaArg) {
        var re = /^(.*hl\.bind\(\s*)(?:mainMod\s*\.\.\s*"[^"]+"|"[^"]+")(\s*,.*)$/
        var m = line.match(re)
        if (!m) return line
        return m[1] + newLuaArg + m[2]
    }

    function applyKeybindChanges(changes, commentOutLineIndex) {
        if (!rawConfigText) return
        var lines = rawConfigText.split("\n")

        // Apply edits to existing lines first
        var inserts = []
        for (var i = 0; i < changes.length; i++) {
            var ch = changes[i]
            var luaArg = formatLuaBindArg(ch.newKeys)
            if (ch.entry.lineIndex >= 0 && ch.entry.lineIndex < lines.length) {
                lines[ch.entry.lineIndex] = replaceBindFirstArg(lines[ch.entry.lineIndex], luaArg)
            } else if (ch.entry.target) {
                inserts.push("hl.bind(" + luaArg + ", hl.dsp.exec_cmd(\"qs ipc call " + ch.entry.target + " " + ch.entry.action + "\"))")
            }
        }

        if (commentOutLineIndex >= 0 && commentOutLineIndex < lines.length) {
            lines[commentOutLineIndex] = "-- [unbound by QBindkey] " + lines[commentOutLineIndex]
        }

        if (inserts.length > 0) {
            var insertAfter = -1
            for (var j = 0; j < lines.length; j++) {
                if (lines[j].indexOf("qs ipc call") !== -1) insertAfter = j
            }
            if (insertAfter === -1) {
                for (var k = 0; k < lines.length; k++) {
                    if (lines[k].indexOf("hl.bind(") !== -1) insertAfter = k
                }
            }
            if (insertAfter >= 0) {
                lines.splice(insertAfter + 1, 0, inserts.join("\n"))
            } else {
                lines.push(inserts.join("\n"))
            }
        }

        var updatedText = lines.join("\n")
        cancelEditing()
        configWriter.writePayload = Qt.btoa(unescape(encodeURIComponent(updatedText)))
        configWriter.running = true
    }

    function deleteKeybind(entry) {
        if (!rawConfigText || !entry || entry.lineIndex < 0) return
        var lines = rawConfigText.split("\n")
        if (entry.lineIndex >= lines.length) return
        lines.splice(entry.lineIndex, 1)
        var updatedText = lines.join("\n")
        cancelEditing()
        configWriter.writePayload = Qt.btoa(unescape(encodeURIComponent(updatedText)))
        configWriter.running = true
    }

    // ── Close ──
    function close() {
        cancelEditing()
        closeRequested()
    }

    // ── Positioning ──
    function positionOppositeFocusedWindow() {
        if (!service) {
            openTargetX = Math.min(12, Math.max(0, (root.width - card.width) / 2))
            return
        }
        var requestedX = PanelPlacement.oppositeTargetX(
            service, root.screen.x, root.width, card.width, 12, "qbindkey")
        var margin = Math.min(12, Math.max(0, (root.width - card.width) / 2))
        var maxX = Math.max(margin, root.width - card.width - margin)
        openTargetX = Math.max(margin, Math.min(requestedX, maxX))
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

    function openFromOppositeSide() {
        Qt.callLater(function() {
            if (!root.visible || root.width <= 0 || card.width <= 0) return
            root.positionOppositeFocusedWindow()
            root.cardX = PanelPlacement.entryX(root.openTargetX, root.width, card.width, root.screen.x, 12)
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    // ── Slide-in ──
    NumberAnimation {
        id: slideIn
        target: root
        property: "cardX"
        to: root.openTargetX
        duration: 300
        easing.type: Easing.OutCubic
    }

    Component.onCompleted: {
        if (service && service.registerCardPlacement) {
            service.registerCardPlacement("qbindkey", function() {
                return { visible: root.visible, width: card.width, x: root.cardX }
            })
        }
        if (visible) {
            openFromOppositeSide()
            configReader.running = true
        }
    }

    Component.onDestruction: {
        if (service && service.unregisterCardPlacement)
            service.unregisterCardPlacement("qbindkey")
    }

    onWidthChanged: {
        if (visible && !slideIn.running && cardX !== openTargetX)
            openFromOppositeSide()
    }

    onVisibleChanged: {
        if (visible) {
            openFromOppositeSide()
            configReader.running = true
        } else {
            cancelEditing()
        }
    }

    Connections {
        target: root.service
        enabled: !!root.service
        function onActiveWindowIdChanged() { root.repositionAfterSwitcher() }
        function onOpenChanged() { if (root.service && !root.service.open) root.repositionAfterSwitcher() }
        function onAppSwitcherHoveredChanged() {
            if (root.service && !root.service.appSwitcherHovered) root.repositionAfterSwitcher()
        }
        function onMoveCardsRightRequested() { root.repositionAfterSwitcher(true) }
        function onMoveCardsLeftRequested() { root.repositionAfterSwitcher(true) }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.panelOpen && !root.capturing
        onActivated: root.close()
    }

    // ── Read hyprland.lua ──
    Process {
        id: configReader
        command: ["cat", "/home/zm5/.config/hypr/hyprland.lua"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => root.parseHyprlandConfig(data)
        }
    }

    // ── Write hyprland.lua and reload ──
    Process {
        id: configWriter
        property string writePayload: ""
        command: [
            "python3", "-c",
            "import base64, sys, subprocess; open('/home/zm5/.config/hypr/hyprland.lua', 'wb').write(base64.b64decode(sys.argv[1])); subprocess.run(['hyprctl', 'reload'], check=False)",
            writePayload
        ]
        onExited: configReader.running = true
    }

    // ── Card ──
    GlowBorder { targetItem: card; cornerRadius: card.radius }

    Rectangle {
        id: card
        width: Math.min(380, root.width - 24)
        height: Math.min(620, root.height - 32)
        x: root.cardX
        y: (parent.height - height) / 2
        radius: 14
        color: "#111722"
        border.color: "#3b4a63"
        border.width: 1

        MouseArea {
            anchors.fill: parent
            onPressed: if (root.service) root.service.raiseCardModule("qbindkey")
        }

        CardCloseButton {
            onClicked: root.close()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // ── Header ──
            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: 24
                spacing: 8

                Text {
                    text: "󰌌"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 18
                    color: "#abc7ff"
                }

                Text {
                    text: "Keybindings"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    color: "#e2e8f0"
                }

                Item { Layout.fillWidth: true }

                // Refresh button
                Rectangle {
                    width: 26; height: 26
                    radius: 6
                    color: refreshArea.containsMouse ? "#273650" : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 14
                        color: "#94a3b8"
                    }
                    MouseArea {
                        id: refreshArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: configReader.running = true
                    }
                }
            }

            // ── Status summary chips ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { key: "all",        label: "All",        icon: "󰋁", clr: "#abc7ff" },
                        { key: "matched",    label: "OK",         icon: "󰄬", clr: matchedColor },
                        { key: "unmatched",  label: "Mismatch",   icon: "󰋗", clr: unmatchedColor },
                        { key: "conflict",   label: "Conflict",   icon: "󱈸", clr: conflictColor },
                        { key: "unassigned", label: "Unset",      icon: "󰜺", clr: unassignedColor },
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 28
                        radius: 6
                        color: activeFilter === modelData.key ? Qt.rgba(
                            Qt.color(modelData.clr).r,
                            Qt.color(modelData.clr).g,
                            Qt.color(modelData.clr).b, 0.15) : (chipHover.containsMouse ? "#1d2a3e" : "transparent")
                        border.color: activeFilter === modelData.key ? modelData.clr : "transparent"
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                text: modelData.icon
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 10
                                color: modelData.clr
                            }
                            Text {
                                text: modelData.key === "all"
                                    ? modelData.label
                                    : countByStatus(modelData.key)
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 9
                                font.weight: Font.Light
                                color: activeFilter === modelData.key ? "#e2e8f0" : "#94a3b8"
                            }
                        }

                        MouseArea {
                            id: chipHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: activeFilter = modelData.key
                        }
                    }
                }
            }

            // ── Separator ──
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: "#2b364a"
            }

            // ── Key capture / conflict banner ──
            Rectangle {
                id: captureBanner
                visible: root.capturing
                Layout.fillWidth: true
                implicitHeight: captureCol.implicitHeight + 16
                radius: 8
                color: root.conflictEntry !== null ? "#2a1922" : "#182234"
                border.color: root.conflictEntry !== null ? conflictColor : "#5476a4"
                border.width: 1

                Item {
                    id: keyCaptureFocus
                    focus: root.capturing
                    Keys.onPressed: function(event) {
                        if (!root.capturing) return
                        if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                            event.accepted = true
                            root.cancelEditing()
                            return
                        }
                        if (root.isModifierOnlyKey(event.key)) {
                            event.accepted = true
                            return
                        }
                        var combo = root.eventToCombo(event)
                        if (combo) {
                            event.accepted = true
                            root.handleCapturedKey(combo)
                        }
                    }
                }

                ColumnLayout {
                    id: captureCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: root.conflictEntry !== null ? "󱈸" : "󰌌"
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 12
                            color: root.conflictEntry !== null ? conflictColor : "#abc7ff"
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.conflictEntry !== null
                                ? ("Conflict: " + root.pendingNewKeys + " → " + root.conflictEntry.label)
                                : ("Edit: " + (root.editingEntry ? root.editingEntry.label : ""))
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: "#e2e8f0"
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: root.conflictEntry !== null
                            ? ("Press a new keybind for \"" + root.conflictEntry.label + "\"")
                            : "Press key combo to assign (Esc to cancel)"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 9
                        font.weight: Font.Light
                        color: root.conflictEntry !== null ? "#f0dd89" : "#94a3b8"
                    }

                    Text {
                        visible: root.captureNotice !== ""
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: root.captureNotice
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 8
                        font.weight: Font.Light
                        color: conflictColor
                    }

                    // Optional modifier toggles (useful when compositor grabs bound SUPER combos)
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6

                        Row {
                            spacing: 4

                            Repeater {
                                model: [
                                    { id: "super", label: "SUPER" },
                                    { id: "ctrl",  label: "CTRL"  },
                                    { id: "alt",   label: "ALT"   },
                                    { id: "shift", label: "SHIFT" },
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool activeMod: modelData.id === "super" ? root.modSuper
                                        : (modelData.id === "ctrl" ? root.modCtrl
                                        : (modelData.id === "alt" ? root.modAlt : root.modShift))

                                    height: 20
                                    width: modLbl.implicitWidth + 10
                                    radius: 4
                                    color: activeMod ? "#22334f" : "#111722"
                                    border.color: activeMod ? "#abc7ff" : "#2b364a"
                                    border.width: 1

                                    Text {
                                        id: modLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: "JetBrainsMono Nerd Font Mono"
                                        font.pixelSize: 8
                                        font.weight: Font.Medium
                                        color: activeMod ? "#abc7ff" : "#8092ab"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.id === "super") root.modSuper = !root.modSuper
                                            else if (modelData.id === "ctrl") root.modCtrl = !root.modCtrl
                                            else if (modelData.id === "alt") root.modAlt = !root.modAlt
                                            else root.modShift = !root.modShift
                                            keyCaptureFocus.forceActiveFocus()
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            spacing: 4

                            Rectangle {
                                visible: root.conflictEntry !== null
                                height: 20
                                width: unbindLbl.implicitWidth + 10
                                radius: 4
                                color: unbindHover.containsMouse ? "#3b1e28" : "#23151d"
                                border.color: "#553040"
                                border.width: 1

                                Text {
                                    id: unbindLbl
                                    anchors.centerIn: parent
                                    text: "Unbind existing"
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 8
                                    font.weight: Font.Light
                                    color: conflictColor
                                }

                                MouseArea {
                                    id: unbindHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.applyKeybindChanges(
                                        [{ entry: root.editingEntry, newKeys: root.pendingNewKeys }],
                                        root.conflictEntry.lineIndex
                                    )
                                }
                            }

                            Rectangle {
                                height: 20
                                width: cancelLbl.implicitWidth + 10
                                radius: 4
                                color: cancelHover.containsMouse ? "#273650" : "#161d2a"
                                border.color: "#2b364a"
                                border.width: 1

                                Text {
                                    id: cancelLbl
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 8
                                    font.weight: Font.Light
                                    color: "#94a3b8"
                                }

                                MouseArea {
                                    id: cancelHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.cancelEditing()
                                }
                            }
                        }
                    }
                }
            }

            // ── Bind list ──
            Item {
                id: listContainer
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: bindList
                    anchors.fill: parent
                    clip: true
                    spacing: 4
                    model: filteredEntries()
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        required property var modelData
                        required property int index

                        readonly property bool isEditing: root.editingEntry !== null &&
                            root.editingEntry.label === modelData.label &&
                            root.editingEntry.lineIndex === modelData.lineIndex
                        readonly property bool itemHovered: entryHover.containsMouse || deleteBtnHover.containsMouse

                        width: bindList.width
                        height: entryColumn.implicitHeight + 14
                        radius: 8
                        color: isEditing ? "#1f2c44" : (itemHovered ? "#1a2234" : "#161d2a")
                        border.color: isEditing ? "#abc7ff"
                                    : (modelData.status === "conflict" ? "#553040"
                                    : (itemHovered ? "#2b364a" : "#1e2738"))
                        border.width: 1

                        MouseArea {
                            id: entryHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: if (root.service) root.service.raiseCardModule("qbindkey")
                            onClicked: root.startEditing(modelData)
                        }

                        ColumnLayout {
                            id: entryColumn
                            anchors {
                                left: parent.left; right: parent.right
                                top: parent.top
                                margins: 10
                                rightMargin: 10
                            }
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                // Status dot
                                Rectangle {
                                    width: 7; height: 7
                                    radius: 3.5
                                    color: statusColor(modelData.status)
                                }

                                // Label
                                Text {
                                    text: modelData.label
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: "#e2e8f0"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                // Status badge
                                Rectangle {
                                    visible: modelData.isQScrollite
                                    width: badgeRow.implicitWidth + 10
                                    height: 18
                                    radius: 4
                                    color: Qt.rgba(
                                        statusColor(modelData.status).r,
                                        statusColor(modelData.status).g,
                                        statusColor(modelData.status).b, 0.12)

                                    RowLayout {
                                        id: badgeRow
                                        anchors.centerIn: parent
                                        spacing: 3
                                        Text {
                                            text: statusIcon(modelData.status)
                                            font.family: "JetBrainsMono Nerd Font Mono"
                                            font.pixelSize: 9
                                            color: statusColor(modelData.status)
                                        }
                                        Text {
                                            text: modelData.status
                                            font.family: "JetBrainsMono Nerd Font Mono"
                                            font.pixelSize: 8
                                            font.weight: Font.Light
                                            color: statusColor(modelData.status)
                                        }
                                    }
                                }

                                // Delete button (hovered & bound)
                                Rectangle {
                                    visible: itemHovered && modelData.lineIndex >= 0
                                    width: 18
                                    height: 18
                                    radius: 4
                                    color: deleteBtnHover.containsMouse ? "#3b1e28" : "#22161c"
                                    border.color: deleteBtnHover.containsMouse ? "#ff6b81" : "#553040"
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.family: "JetBrainsMono Nerd Font Mono"
                                        font.pixelSize: 10
                                        color: deleteBtnHover.containsMouse ? "#ff6b81" : "#e07a8a"
                                    }

                                    MouseArea {
                                        id: deleteBtnHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.deleteKeybind(modelData)
                                    }
                                }
                            }

                            // Key binding display
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Item { width: 13 }  // indent to align with label

                                // Keys
                                Repeater {
                                    model: modelData.keys !== "—" ? modelData.keys.split(" + ") : ["—"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        visible: modelData !== "—"
                                        width: Math.max(keyText.implicitWidth + 10, 24)
                                        height: 20
                                        radius: 4
                                        color: "#0d1117"
                                        border.color: "#2b364a"
                                        border.width: 1

                                        Text {
                                            id: keyText
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: "JetBrainsMono Nerd Font Mono"
                                            font.pixelSize: 9
                                            font.weight: Font.Medium
                                            color: "#abc7ff"
                                        }
                                    }
                                }

                                Text {
                                    visible: modelData.extraKeyCount > 0
                                    text: "+" + modelData.extraKeyCount
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 9
                                    font.weight: Font.Medium
                                    color: conflictColor
                                }

                                Text {
                                    visible: modelData.keys === "—"
                                    text: "no binding"
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 9
                                    font.weight: Font.Light
                                    font.italic: true
                                    color: "#657188"
                                }

                                Item { Layout.fillWidth: true }

                                // IPC target
                                Text {
                                    visible: modelData.target !== ""
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideRight
                                    text: modelData.target + (modelData.boundAction !== "" ? " " + modelData.boundAction : "")
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 8
                                    font.weight: Font.Light
                                    color: "#657188"
                                }
                            }

                            // Mismatch detail
                            Text {
                                visible: modelData.status === "unmatched" && modelData.isQScrollite
                                Layout.fillWidth: true
                                Layout.leftMargin: 13
                                text: visible ? ("expected: " + modelData.action + " → got: " + modelData.boundAction) : ""
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 8
                                font.weight: Font.Light
                                color: unmatchedColor
                            }

                            // Conflict detail
                            Text {
                                visible: modelData.status === "conflict"
                                Layout.fillWidth: true
                                Layout.leftMargin: 13
                                text: visible ? (modelData.conflictReason || "multiple bindings found") : ""
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 8
                                font.weight: Font.Light
                                color: conflictColor
                            }
                        }
                    }

                    // Empty state
                    Text {
                        anchors.centerIn: parent
                        visible: bindList.count === 0
                        text: activeFilter === "all" ? "Loading…" : "No " + activeFilter + " bindings"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 11
                        font.weight: Font.Light
                        color: "#657188"
                    }

                    ScrollBar.vertical: ScrollBar {
                        parent: listContainer
                        anchors.top: bindList.top
                        anchors.right: bindList.right
                        anchors.bottom: bindList.bottom
                        policy: ScrollBar.AsNeeded
                    }
                }

                VerticalOverflowFade {
                    target: bindList
                    fadeColor: "#111722"
                    fadeHeight: 18
                }
            }

            // ── Footer ──
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: "#2b364a"
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: "󰌌"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 10
                    color: "#657188"
                }
                Text {
                    text: hyprlandBinds.length + " binds"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 9
                    font.weight: Font.Light
                    color: "#657188"
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "hyprland.lua"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 9
                    font.weight: Font.Light
                    color: "#657188"
                }
            }
        }
    }
}
