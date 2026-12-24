import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris

QtObject {
    id: service

    property bool open: false
    property bool pending: false
    property bool closing: false
    property bool closeToCenter: false
    property bool dismissedManually: false

    property bool enabled: true
    property alias timeout: idleSettings.compactClockTimeout
    property alias onMediaPlaying: idleSettings.compactClockOnMediaPlaying
    property alias textSize: idleSettings.compactClockTextSize
    property alias backgroundOpacity: idleSettings.clockCardBackgroundOpacity
    property alias useNativeIdleMonitor: idleSettings.useNativeIdleMonitor
    property alias clockCardEnabled: idleSettings.clockCardEnabled
    property alias clockTimeout: idleSettings.clockTimeout
    property alias idleClockTimeout: idleSettings.clockTimeout
    property alias compactClockTimeout: idleSettings.compactClockTimeout
    property alias compactClockEnabled: idleSettings.compactClockEnabled
    property alias compactClockOnMediaPlaying: idleSettings.compactClockOnMediaPlaying
    property alias compactClockTextSize: idleSettings.compactClockTextSize
    property alias dimDisplayEnabled: idleSettings.dimDisplayEnabled
    property alias dimTimeout: idleSettings.dimTimeout
    property alias idleDimTimeout: idleSettings.dimTimeout
    property alias displayOffTimeout: idleSettings.displayOffTimeout
    property alias idleDisplayOffTimeout: idleSettings.displayOffTimeout
    property alias lockTimeout: idleSettings.lockTimeout
    property alias idleLockTimeout: idleSettings.lockTimeout
    property alias idleClockTextColor: idleSettings.clockTextColor
    property alias idleDateTextColor: idleSettings.dateTextColor
    property alias localWeatherLocation: idleSettings.localWeatherLocation
    property alias iconTheme: idleSettings.iconTheme
    property alias idleClockTextSize: idleSettings.clockTextSize
    property alias clockCardBackgroundOpacity: idleSettings.clockCardBackgroundOpacity
    property alias clockShatterAnimationEnabled: idleSettings.clockShatterAnimationEnabled
    property alias clockSlideAnimationEnabled: idleSettings.clockSlideAnimationEnabled
    property alias showRssUsage: idleSettings.showRssUsage
    property alias emptyWorkspaceAction: idleSettings.emptyWorkspaceAction
    property alias appSwitcherAutoHideTimeout: idleSettings.appSwitcherAutoHideTimeout
    property alias columnWidthSmall: idleSettings.columnWidthSmall
    property alias columnWidthMedium: idleSettings.columnWidthMedium
    property alias columnWidthLarge: idleSettings.columnWidthLarge
    property string idleApplyStatus: ""
    property bool nativeDisplayDimmed: false
    property bool nativeDisplayOff: false
    property bool settingsLoaded: false
    property string gDictCalcSavedExpression: ""
    property bool clipboardStorageReady: false
    property alias clipboardHistory: clipboardHistoryStore.history

    // External coordination hooks (bound/connected by shell.qml)
    property bool canOpen: true
    property bool idleConfigOpen: false
    property bool clockOpen: false
    property bool compactClockHovered: false
    property var notificationService: null
    readonly property int unreadNotificationCount: notificationService ? notificationService.unread.length : 0

    property var now: new Date()
    property bool colonVisible: true

    signal openingRequested()
    signal openCalendarRequested()
    signal raiseRequested()
    signal openClockRequested()
    signal closeClockOnActivityRequested()

    onEnabledChanged: {
        if (!enabled) {
            openTimer.stop();
            pending = false;
            close();
        }
    }

    property var clipboardHistoryFile: FileView {
        id: clipboardHistoryFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/clipboard-history.json"
        blockWrites: true
        onLoaded: {
            service.clipboardStorageReady = true;
            service.sanitizeClipboardHistory();
            service.rememberClipboardText(Quickshell.clipboardText);
        }
        onLoadFailed: function(error) {
            console.warn("[Clipboard] History load failed:", error);
            service.clipboardStorageReady = true;
            service.rememberClipboardText(Quickshell.clipboardText);
        }
        onAdapterUpdated: {
            if (service.clipboardStorageReady) writeAdapter();
        }
        onSaveFailed: function(error) { console.warn("[Clipboard] History save failed:", error); }

        JsonAdapter {
            id: clipboardHistoryStore
            property var history: []
        }
    }

    property bool _suppressClipboardRemember: false
    readonly property string clipboardImageDir: (Quickshell.env("HOME") || "") + "/.config/quickshell/clipboard-images"

    property var _clipboardClearSuppressTimer: Timer {
        interval: 400
        repeat: false
        onTriggered: service._suppressClipboardRemember = false
    }

    readonly property string imageEntryPrefix: "__QS_IMG__|"

    function parseClipboardImageItem(item) {
        if (item && typeof item === "object" && item.type === "image" && item.path) {
            return {
                mime: String(item.mime || "image/png"),
                hash: String(item.hash || ""),
                path: String(item.path)
            };
        }
        var s = String(item || "");
        if (s.indexOf(imageEntryPrefix) !== 0) return null;
        var rest = s.slice(imageEntryPrefix.length);
        var p1 = rest.indexOf("|");
        if (p1 < 0) return null;
        var p2 = rest.indexOf("|", p1 + 1);
        if (p2 < 0) return null;
        var path = rest.slice(p2 + 1);
        if (!path) return null;
        return {
            mime: rest.slice(0, p1) || "image/png",
            hash: rest.slice(p1 + 1, p2),
            path: path
        };
    }

    function encodeClipboardImageItem(path, mime, hash) {
        return imageEntryPrefix + String(mime || "image/png") + "|" + String(hash || "") + "|" + String(path || "");
    }

    function isClipboardImageItem(item) {
        return !!parseClipboardImageItem(item);
    }

    function clipboardItemKey(item) {
        var img = parseClipboardImageItem(item);
        if (img) return encodeClipboardImageItem(img.path, img.mime, img.hash);
        return String(item || "");
    }

    function sanitizeClipboardHistory() {
        var current = clipboardHistory || [];
        var cleaned = [];
        var seen = {};
        for (var i = 0; i < current.length; i++) {
            var raw = current[i];
            if (typeof raw !== "string") {
                var img = parseClipboardImageItem(raw);
                if (!img) continue;
                raw = encodeClipboardImageItem(img.path, img.mime, img.hash);
            }
            if (!raw || raw === "[object V4ReferenceObject]" || raw === "[object Object]") continue;
            if (seen[raw]) continue;
            seen[raw] = true;
            cleaned.push(raw);
        }
        if (cleaned.length !== current.length)
            clipboardHistory = cleaned;
    }

    property var clipboardWatchProcess: Process {
        id: clipboardWatchProcess
        command: ["wl-paste", "--watch", "sh", "-c", "printf 'CLIP_CHANGED\\n'"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                if (line.trim() === "CLIP_CHANGED" && !service._suppressClipboardRemember) {
                    if (!clipboardImageCaptureProcess.running)
                        clipboardImageCaptureProcess.running = true;
                }
            }
        }
    }

    property var clipboardImageCaptureProcess: Process {
        id: clipboardImageCaptureProcess
        command: [
            "bash", "-c",
            "types=$(wl-paste --list-types 2>/dev/null || true); " +
            "mime=''; " +
            "if printf '%s\\n' \"$types\" | grep -qx 'image/png'; then mime='image/png'; " +
            "else mime=$(printf '%s\\n' \"$types\" | grep -m1 '^image/' || true); fi; " +
            "[ -z \"$mime\" ] && exit 0; " +
            "dir=\"$HOME/.config/quickshell/clipboard-images\"; mkdir -p \"$dir\"; " +
            "tmp=\"$dir/.tmp-$$\"; " +
            "if ! wl-paste --type \"$mime\" > \"$tmp\" 2>/dev/null || [ ! -s \"$tmp\" ]; then rm -f \"$tmp\"; exit 0; fi; " +
            "hash=$(sha256sum \"$tmp\" | cut -d' ' -f1); " +
            "ext=${mime#image/}; ext=${ext%%;*}; [ \"$ext\" = 'jpeg' ] && ext='jpg'; [ -z \"$ext\" ] && ext='png'; " +
            "dest=\"$dir/$hash.$ext\"; " +
            "if [ ! -f \"$dest\" ]; then mv -f \"$tmp\" \"$dest\"; else rm -f \"$tmp\"; fi; " +
            "printf 'IMG:%s|%s|%s\\n' \"$mime\" \"$dest\" \"$hash\""
        ]
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                var text = String(line || "").trim();
                if (text.indexOf("IMG:") !== 0) return;
                var parts = text.slice(4).split("|");
                if (parts.length < 3) return;
                service.rememberClipboardImage(parts[1], parts[0], parts[2]);
            }
        }
    }

    function rememberClipboardText(text) {
        if (_suppressClipboardRemember) return;
        var value = String(text || "");
        if (!value.length || value === "[object V4ReferenceObject]") return;
        if (clipboardHistory.length && clipboardHistory[0] === value) return;
        var next = clipboardHistory.filter(function(item) { return String(item || "") !== value; });
        next.unshift(value);
        clipboardHistory = next.slice(0, 50);
    }

    function rememberClipboardImage(path, mime, hash) {
        if (_suppressClipboardRemember || !path) return;
        var entry = encodeClipboardImageItem(path, mime, hash);
        if (clipboardHistory.length && clipboardHistory[0] === entry) return;
        var next = clipboardHistory.filter(function(item) { return String(item || "") !== entry; });
        next.unshift(entry);
        clipboardHistory = next.slice(0, 50);
    }

    function copyClipboardImage(item) {
        var img = parseClipboardImageItem(item);
        if (!img) return;
        _suppressClipboardRemember = true;
        _clipboardClearSuppressTimer.restart();
        Quickshell.execDetached([
            "sh", "-c",
            "wl-copy --type \"$1\" < \"$2\"",
            "_", img.mime, img.path
        ]);
        var entry = encodeClipboardImageItem(img.path, img.mime, img.hash);
        if (clipboardHistory.length && clipboardHistory[0] !== entry) {
            var next = clipboardHistory.filter(function(x) { return String(x || "") !== entry; });
            next.unshift(entry);
            clipboardHistory = next.slice(0, 50);
        }
    }

    function clearSystemClipboard() {
        _suppressClipboardRemember = true;
        _clipboardClearSuppressTimer.restart();
        Quickshell.clipboardText = "";
        Quickshell.execDetached(["wl-copy", "--clear"]);
    }

    function removeClipboardHistoryItem(target) {
        var key = clipboardItemKey(target);
        if (!key.length) return;
        clipboardHistory = clipboardHistory.filter(function(item) { return clipboardItemKey(item) !== key; });
        var img = parseClipboardImageItem(target);
        if (img) {
            var stillUsed = clipboardHistory.some(function(item) {
                var parsed = parseClipboardImageItem(item);
                return parsed && parsed.path === img.path;
            });
            if (!stillUsed) Quickshell.execDetached(["rm", "-f", img.path]);
        } else if (String(Quickshell.clipboardText || "") === key) {
            clearSystemClipboard();
        }
    }

    function clearClipboardHistory() {
        _suppressClipboardRemember = true;
        _clipboardClearSuppressTimer.restart();
        clipboardHistory = [];
        Quickshell.execDetached(["sh", "-c", "rm -rf \"$HOME/.config/quickshell/clipboard-images\""]);
        clearSystemClipboard();
    }

    property var idleSettingsFile: FileView {
        id: idleSettingsFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/idle-settings.json"
        onLoaded: {
            service.settingsLoaded = true;
            if (service.useNativeIdleMonitor) {
                Quickshell.execDetached(["pkill", "-x", "hypridle"]);
            }
        }
        onLoadFailed: {
            service.settingsLoaded = true;
        }
        onAdapterUpdated: {
            writeAdapter();
            service.idleApplyStatus = "Pending changes — press Apply";
        }
        onSaveFailed: function(error) {
            service.idleApplyStatus = "Could not save settings";
            console.warn("[IdleSettings] Save failed:", error);
        }

        JsonAdapter {
            id: idleSettings
            property int clockTimeout: 9
            property int compactClockTimeout: 3
            property bool compactClockEnabled: true
            property bool compactClockOnMediaPlaying: false
            property bool clockCardEnabled: true
            property bool dimDisplayEnabled: true
            property bool useNativeIdleMonitor: false
            property int dimTimeout: 15
            property int displayOffTimeout: 21
            property int lockTimeout: 26
            property string clockTextColor: "#e2e8f0"
            property string dateTextColor: "#94a3b8"
            property string localWeatherLocation: "Jakarta"
            property string iconTheme: "Suru++"
            property int clockTextSize: 96
            property int compactClockTextSize: 36
            property int clockCardBackgroundOpacity: 100
            property bool clockShatterAnimationEnabled: true
            property bool clockSlideAnimationEnabled: false
            property bool showRssUsage: false
            property string emptyWorkspaceAction: "none"
            property int appSwitcherAutoHideTimeout: 2
            property int columnWidthSmall: 50
            property int columnWidthMedium: 69
            property int columnWidthLarge: 92
        }
    }

    property var idleApplyProcess: Process {
        id: idleApplyProcess
        running: false
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0) {
                service.idleApplyStatus = "GTK/Qt theme saved; hypridle restarted";
            } else {
                service.idleApplyStatus = "Apply failed (exit " + exitCode + ")";
                console.warn("[IdleSettings] Apply script exited with code", exitCode, exitStatus);
            }
        }
        stderr: StdioCollector {
            onTextChanged: {
                if (text && text.trim().length > 0) console.warn("[IdleSettings]", text.trim());
            }
        }
    }

    function applyIdleSettings() {
        idleApplyStatus = "Saving settings…";
        idleApplyProcess.exec({
            command: [
                "python3",
                (Quickshell.env("HOME") || "") + "/.config/quickshell/apply-idle-settings.py",
                compactClockTimeout.toString(),
                idleClockTimeout.toString(),
                idleDimTimeout.toString(),
                idleDisplayOffTimeout.toString(),
                idleLockTimeout.toString(),
                compactClockEnabled.toString(),
                clockCardEnabled.toString(),
                dimDisplayEnabled.toString(),
                idleClockTextColor,
                idleClockTextSize.toString(),
                compactClockTextSize.toString(),
                iconTheme,
                useNativeIdleMonitor.toString()
            ]
        });
    }

    property var clockTimer: Timer {
        interval: 1000
        repeat: true
        running: service.open
        onTriggered: {
            service.now = new Date();
            service.colonVisible = !service.colonVisible;
        }
    }

    onCanOpenChanged: {
        if (canOpen && pending && !openTimer.running)
            openTimer.restart();
    }

    property var openTimer: Timer {
        interval: 100
        repeat: false
        onTriggered: {
            if (!service.pending) return;
            if (!service.canOpen) {
                if (!service.idleConfigOpen && !service.clockOpen)
                    service.pending = false;
                return;
            }
            service.pending = false;
            service.now = new Date();
            service.open = true;
        }
    }

    property var mediaPlaybackIdleMonitor: IdleMonitor {
        enabled: service.enabled && service.onMediaPlaying && service.hasPlayingMedia()
        timeout: Math.max(1, Number(service.timeout) || 3)
        respectInhibitors: false
        onIsIdleChanged: {
            if (!service.enabled || !service.onMediaPlaying || !service.hasPlayingMedia())
                return;
            if (isIdle)
                service.request();
        }
    }

    property var nativeClockCardIdleMonitor: IdleMonitor {
        enabled: service.settingsLoaded && service.useNativeIdleMonitor && service.clockCardEnabled && !service.compactClockHovered
        timeout: Math.max(1, Number(service.clockTimeout) || 9)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor || !service.clockCardEnabled) return;
            if (isIdle) {
                if (service.canOpen && !service.idleConfigOpen && !service.clockOpen &&
                        !(service.onMediaPlaying && service.hasPlayingMedia()))
                    service.openClockRequested();
            } else {
                service.closeClockOnActivityRequested();
            }
        }
    }

    onDimDisplayEnabledChanged: {
        if (!dimDisplayEnabled) restoreDimDisplay();
    }

    onUseNativeIdleMonitorChanged: {
        if (!useNativeIdleMonitor) restoreDimDisplay();
    }

    Component.onDestruction: restoreDimDisplay()

    function restoreDimDisplay() {
        if (!nativeDisplayDimmed) return;
        nativeDisplayDimmed = false;
        Quickshell.execDetached(["brightnessctl", "-r"]);
    }

    property var nativeDimIdleMonitor: IdleMonitor {
        enabled: service.settingsLoaded && service.useNativeIdleMonitor && service.dimDisplayEnabled
        timeout: Math.max(1, Number(service.dimTimeout) || 15)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor) return;
            if (isIdle) {
                if (service.dimDisplayEnabled && !service.idleConfigOpen &&
                        !service.nativeDisplayOff && !service.hasPlayingMedia()) {
                    service.nativeDisplayDimmed = true;
                    Quickshell.execDetached([
                        "sh", "-c",
                        "cur=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%'); [ -n \"$cur\" ] && [ \"$cur\" -le 10 ] || brightnessctl -s set 10%"
                    ]);
                }
            } else {
                service.restoreDimDisplay();
            }
        }
    }

    property var nativeDisplayOffIdleMonitor: IdleMonitor {
        enabled: service.settingsLoaded && service.useNativeIdleMonitor
        timeout: Math.max(1, Number(service.displayOffTimeout) || 21)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor) return;
            if (isIdle) {
                if (!service.hasPlayingMedia()) {
                    service.nativeDisplayOff = true;
                    Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"disable\" })"]);
                }
            } else if (service.nativeDisplayOff) {
                service.nativeDisplayOff = false;
                Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"enable\" })"]);
            }
        }
    }

    property var nativeLockIdleMonitor: IdleMonitor {
        enabled: service.settingsLoaded && service.useNativeIdleMonitor
        timeout: Math.max(1, Number(service.lockTimeout) || 26)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor) return;
            if (isIdle && !service.hasPlayingMedia()) {
                Quickshell.execDetached(["bash", "-c", "pidof hyprlock >/dev/null || exec hyprlock"]);
            }
        }
    }

    function hasPlayingMedia() {
        var players = Mpris.players.values || [];
        for (var i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return true;
        }
        return false;
    }

    function show() {
        request();
    }

    function showFromEdge() {
        dismissedManually = false;
        request();
    }

    function toggleFromEdge() {
        if (pending || (open && !closing)) {
            dismissedManually = true;
            close();
            return;
        }
        dismissedManually = false;
        request();
    }

    function request() {
        if (!enabled) return;
        if (!canOpen) {
            openTimer.stop();
            pending = false;
            return;
        }
        openingRequested();

        if (open) {
            // Do not reverse an active dismissal just because the trigger fires
            // again during its closing animation.
            return;
        }
        pending = true;
        openTimer.restart();
    }

    function close(toCenter) {
        if (pending) {
            pending = false;
            openTimer.stop();
        }
        if (!open || closing) return;
        closeToCenter = toCenter === true;
        closing = true;
    }

    function finishClose() {
        closing = false;
        open = false;
        closeToCenter = false;
    }

    function openCalendar() {
        openCalendarRequested();
    }
}
