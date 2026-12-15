import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: service

    property string explicitCompositor: ""
    property string detectedCompositor: "hyprland"
    readonly property string activeCompositor: explicitCompositor !== "" ? explicitCompositor : detectedCompositor

    property bool enabled: true
    property int cornerSize: 3
    property int cooldownMs: 350
    property bool visualFeedback: true

    property var lastTriggers: ({})
    property var savedWidthFractions: ({})
    // Niri does not expose the focused column width through the command used
    // below, so retain the last value we applied for its click-to-toggle flow.
    property real niriAppliedWidthFraction: 1.0
    property real niriPreviousWidthFraction: 1.0

    property var switcherService: null

    signal cornerTriggered(string corner, string screenName)

    function detectCompositor() {
        var envComp = (Quickshell.env("QS_COMPOSITOR") || "").trim().toLowerCase();
        if (envComp === "niri" || envComp === "hyprland") {
            explicitCompositor = envComp;
            console.log("[HotCorner] Compositor set via QS_COMPOSITOR:", explicitCompositor);
            return;
        }

        var niriSock = Quickshell.env("NIRI_SOCKET");
        var desktop = (Quickshell.env("XDG_CURRENT_DESKTOP") || "").toLowerCase();
        detectedCompositor = ((niriSock && niriSock !== "") || desktop.indexOf("niri") !== -1)
            ? "niri" : "hyprland";
        console.log("[HotCorner] Compositor auto-detected:", detectedCompositor);
    }

    function execCompositorAction(niriAction, hyprDispatch) {
        Quickshell.execDetached(activeCompositor === "niri"
            ? ["niri", "msg", "action", niriAction]
            : ["hyprctl", "dispatch", hyprDispatch]);
    }

    function switchFocusRight() { execCompositorAction("focus-column-right", "hl.dsp.layout(\"focus r\")"); }
    function switchFocusLeft()  { execCompositorAction("focus-column-left",  "hl.dsp.layout(\"focus l\")"); }

    property Process _queryProcess: Process {
        property string mode: ""
        command: ["bash", "-c", "hyprctl activewindow -j && echo '---MON---' && hyprctl monitors -j"]
        stdout: StdioCollector { id: queryOutput }
        onExited: function(exitCode) {
            if (exitCode !== 0) return;
            var parts = queryOutput.text.split("---MON---");
            if (parts.length < 2) return;
            try {
                var win = JSON.parse(parts[0].trim());
                var mons = JSON.parse(parts[1].trim());
                if (!win || !win.size || !win.at || !mons || mons.length === 0) return;

                var mon = mons[0];
                var foundById = false;
                for (var i = 0; i < mons.length; i++) {
                    if (mons[i].id === win.monitor) {
                        mon = mons[i];
                        foundById = true;
                        break;
                    }
                }
                if (!foundById) {
                    for (var j = 0; j < mons.length; j++) {
                        if (mons[j].focused) {
                            mon = mons[j];
                            break;
                        }
                    }
                }

                var scale = (mon.scale && mon.scale > 0) ? mon.scale : 1.0;
                var monLogicalWidth = Math.max(1, mon.width / scale);

                if (_queryProcess.mode.indexOf("width:") === 0) {
                    var targetWidth = Number(_queryProcess.mode.slice("width:".length));
                    if (!isFinite(targetWidth) || targetWidth <= 0 || targetWidth > 1) return;
                    var frac = win.size[0] / monLogicalWidth;
                    var addr = String(win.address || "");
                    if (Math.abs(frac - targetWidth) < 0.04) {
                        var restore = service.savedWidthFractions[addr];
                        if (!restore || Math.abs(restore - targetWidth) < 0.04) restore = 1.0;
                        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.layout(\"colresize " + String(restore) + "\")"]);
                    } else {
                        if (addr) {
                            var next = Object.assign({}, service.savedWidthFractions);
                            var rounded = Math.round(frac * 100) / 100;
                            next[addr] = rounded >= 0.96 ? 1.0 : Math.max(0.2, Math.min(1.0, rounded));
                            service.savedWidthFractions = next;
                        }
                        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.layout(\"colresize " + String(targetWidth) + "\")"]);
                    }
                }
            } catch (e) {
                console.log("[HotCorner] Failed to parse Hyprland state:", e);
            }
        }
    }

    function toggleWidthFraction(widthFraction) {
        if (activeCompositor === "niri") {
            var target = Math.max(0.2, Math.min(1.0, widthFraction));
            var next = Math.abs(niriAppliedWidthFraction - target) < 0.04
                ? niriPreviousWidthFraction : target;
            if (Math.abs(next - niriAppliedWidthFraction) >= 0.04)
                niriPreviousWidthFraction = niriAppliedWidthFraction;
            niriAppliedWidthFraction = next;
            execCompositorAction("set-column-width \"" + String(Math.round(next * 100)) + "%\"", "");
            return;
        }
        if (_queryProcess.running) return;
        _queryProcess.mode = "width:" + String(widthFraction);
        _queryProcess.running = true;
    }

    function toggleFullWidth() { toggleWidthFraction(1.0); }
    function toggleThirtySixPercentWidth() { toggleWidthFraction(0.36); }

    function centerFocusedWindow() {
        execCompositorAction("center-column", "hl.dsp.layout(\"center\")");
    }

    function toggleQNote() {
        if (!switcherService) return;
        if (switcherService.qNoteOpen) switcherService.closeQNote();
        else switcherService.openQNote();
    }

    function triggerCorner(corner, screenName, clickButton) {
        if (!enabled) return false;
        var normalizedCorner = String(corner || "").replace(/_/g, "-");
        var clickActions = {
            "bottom-right": switchFocusRight,
            "bottom-left":  switchFocusLeft,
            "top-right":    centerFocusedWindow,
            "top-left":     toggleFullWidth
        };
        var rightClickActions = {
            "bottom-right": switchFocusLeft,
            "bottom-left":  switchFocusRight,
            "top-right":    toggleQNote,
            "top-left":     toggleThirtySixPercentWidth
        };

        var isLeftClick = (clickButton === true || clickButton === "left");
        var isRightClick = (clickButton === "right");
        if (isRightClick && !rightClickActions[normalizedCorner]) return false;

        var useRightClickAction = isRightClick && !!rightClickActions[normalizedCorner];
        var useLeftClickAction = isLeftClick && !!clickActions[normalizedCorner];
        var action = useRightClickAction
            ? rightClickActions[normalizedCorner]
            : (useLeftClickAction ? clickActions[normalizedCorner] : null);
        if (!action) return false;

        var cooldownKey = useRightClickAction
            ? (normalizedCorner + ":right-click")
            : (useLeftClickAction ? (normalizedCorner + ":click") : normalizedCorner);
        var now = Date.now();
        if (now - (lastTriggers[cooldownKey] || 0) < cooldownMs) return false;
        lastTriggers[cooldownKey] = now;
        action();
        cornerTriggered(normalizedCorner, screenName || "");
        return true;
    }

    Component.onCompleted: {
        detectCompositor();
    }
}
