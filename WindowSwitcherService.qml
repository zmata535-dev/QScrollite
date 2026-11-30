import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland

QtObject {
    id: service

    property var wallpaperService: null
    property var notificationService: null
    property var pendingNotificationSender: null
    property bool open: false
    property bool appSwitcherHovered: false
    property bool appSwitcherClosePending: false
    property int volumePercent: 0
    property bool volumeMuted: false
    property bool volumeOsdVisible: false
    property int brightnessPercent: 0
    property bool brightnessOsdVisible: false
    property bool networkConnected: false
    property bool bluetoothOpen: false
    property bool bluetoothScanning: false
    property bool bluetoothPowered: false
    property bool bluetoothConnected: false
    property bool bluetoothDaemonReady: false
    property bool bluetoothScanOnOpen: false
    property bool bluetoothPowerAfterServiceStart: false
    property bool bluetoothSettingsReady: false
    property bool startupBluetoothReconnectChecked: false
    property string lastBluetoothDeviceAddress: ""
    property var bluetoothDevices: []
    property string bluetoothMessage: ""
    property string bluetoothCommandOutput: ""
    property string bluetoothRepairAddress: ""
    property string bluetoothConnectAfterPairAddress: ""
    property bool appMenuOpen: false
    property bool appMenuPending: false
    property string appMenuInitialText: ""
    property bool gDictCalcOpen: false
    property string raisedCardModule: ""
    property bool forceCardsRight: false
    signal moveCardsRightRequested()
    onActiveWindowIdChanged: forceCardsRight = false
    function moveOpenCardsToRight() {
        forceCardsRight = true
        moveCardsRightRequested()
    }
    property string gDictCalcInitialQuery: ""
    property string gDictCalcSavedExpression: ""
    property bool qSysMonOpen: false
    property bool qNoteOpen: false
    property string pendingClipboardNoteText: ""
    property alias qNoteNotes: qNoteStore.notes
    property alias qNoteCurrentIndex: qNoteStore.currentIndex
    property alias qNoteLegacyText: qNoteStore.noteText
    property alias qNoteInitialized: qNoteStore.initialized
    property bool qNoteStorageReady: false
    property bool clipboardOpen: false
    property bool qTextPickerOpen: false
    property bool qTextPickerCapturing: false
    property bool qTextPickerCancelRequested: false
    property string qTextPickerResult: ""
    property string qTextPickerStatus: "Select a screen region to extract text."
    property alias clipboardHistory: clipboardHistoryStore.history
    property bool clipboardStorageReady: false
    property bool calendarOpen: false
    property bool calendarPending: false
    property bool clockOpen: false
    property bool clockOpenAllowedDuringPlayback: false
    property bool compactClockOpen: false
    property var clockNow: new Date()
    property bool clockColonVisible: true
    property int clockTickCount: 0
    property bool compactClockPending: false
    property bool compactClockClosing: false
    property bool compactClockCloseToCenter: false
    property bool compactClockClockHovered: false
    property bool compactClockControlsHovered: false
    readonly property bool compactClockCardHovered:
        compactClockClockHovered || compactClockControlsHovered
    property var compactClockPointerExitTimer: Timer {
        interval: 240
        repeat: false
        onTriggered: {
            if (!service.compactClockCardHovered)
                service.closeCompactClock();
        }
    }
    property bool clockCloseRequested: false
    property bool clockSlideCloseRequested: false
    property bool idleConfigOpen: false
    property string idleApplyStatus: ""
    property alias idleClockTimeout: idleSettings.clockTimeout
    property alias compactClockTimeout: idleSettings.compactClockTimeout
    property alias compactClockEnabled: idleSettings.compactClockEnabled
    property alias compactClockOnMediaPlaying: idleSettings.compactClockOnMediaPlaying
    property alias clockCardEnabled: idleSettings.clockCardEnabled
    property alias dimDisplayEnabled: idleSettings.dimDisplayEnabled
    property alias useNativeIdleMonitor: idleSettings.useNativeIdleMonitor
    property bool nativeDisplayDimmed: false
    property bool nativeDisplayOff: false
    onCompactClockEnabledChanged: {
        if (!compactClockEnabled) {
            compactClockOpenTimer.stop();
            compactClockPending = false;
            closeCompactClock();
        }
    }
    onClockCardEnabledChanged: {
        if (!clockCardEnabled) {
            clockOpenTimer.stop();
            if (clockOpen) requestClockClose();
        }
    }
    property alias idleDimTimeout: idleSettings.dimTimeout
    property alias idleDisplayOffTimeout: idleSettings.displayOffTimeout
    property alias idleLockTimeout: idleSettings.lockTimeout
    property alias idleClockTextColor: idleSettings.clockTextColor
    property alias idleDateTextColor: idleSettings.dateTextColor
    property alias localWeatherLocation: idleSettings.localWeatherLocation
    property alias idleClockTextSize: idleSettings.clockTextSize
    property alias compactClockTextSize: idleSettings.compactClockTextSize
    property alias iconTheme: idleSettings.iconTheme
    property alias clockCardBackgroundOpacity: idleSettings.clockCardBackgroundOpacity
    property alias clockShatterAnimationEnabled: idleSettings.clockShatterAnimationEnabled
    property alias clockSlideAnimationEnabled: idleSettings.clockSlideAnimationEnabled
    property alias showRssUsage: idleSettings.showRssUsage
    property alias showSwitcherSystemControls: switcherUiSettings.showSystemControls
    onShowSwitcherSystemControlsChanged: {
        if (showSwitcherSystemControls && open) {
            refreshNetwork()
            if (!brightnessReadProcess.running) brightnessReadProcess.running = true
            refreshBluetooth()
        } else if (!showSwitcherSystemControls && networkReadProcess.running) {
            networkReadProcess.running = false
        }
    }
    property alias emptyWorkspaceAction: idleSettings.emptyWorkspaceAction
    property alias autoHideAppSwitcherOnPointerLeave: idleSettings.autoHideAppSwitcherOnPointerLeave
    onEmptyWorkspaceActionChanged: lastEmptyWorkspaceKey = ""
    property alias pinnedApps: pinnedAppsStore.pinnedApps
    property alias columnWidthSmall: idleSettings.columnWidthSmall
    property alias columnWidthMedium: idleSettings.columnWidthMedium
    property alias columnWidthLarge: idleSettings.columnWidthLarge
    property bool previewOnHover: false
    property var workspaces: []
    property var hoveredWindow: null
    property string activeCompositor: "hyprland"
    property string activeWindowId: ""
    property string activeWorkspaceId: ""
    property bool activeWorkspaceEmpty: false
    property string pendingEmptyWorkspaceClose: ""
    property string lastEmptyWorkspaceKey: ""
    property bool isRefreshing: false
    property bool refreshPending: false
    property var emptyWorkspaceSelectionTimer: Timer {
        interval: 600
        repeat: false
        onTriggered: {
            if (service.activeWorkspaceEmpty) {
                service.lastEmptyWorkspaceKey = "";
                service.updateEmptyWorkspaceAction(true);
            }
        }
    }

    readonly property int unreadNotificationCount: notificationService ? notificationService.unread.length : 0
    readonly property bool doNotDisturb: notificationService ? notificationService.doNotDisturb : false

    property var mediaPlaybackIdleMonitor: IdleMonitor {
        id: mediaPlaybackIdleMonitor
        enabled: service.compactClockEnabled && service.compactClockOnMediaPlaying && service.hasPlayingMedia()
        timeout: service.compactClockTimeout
        respectInhibitors: false
        onIsIdleChanged: {
            if (!service.compactClockEnabled || !service.compactClockOnMediaPlaying || !service.hasPlayingMedia())
                return
            if (isIdle)
                service.requestCompactClock()
            else if (service.compactClockOpen || service.compactClockPending)
                service.closeCompactClock()
        }
    }

    property var nativeCompactClockIdleMonitor: IdleMonitor {
        enabled: service.useNativeIdleMonitor && service.compactClockEnabled
        timeout: Math.max(1, Number(service.compactClockTimeout) || 3)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor || !service.compactClockEnabled) return
            if (isIdle) {
                if (!service.idleConfigOpen && !service.clockOpen &&
                        !(service.compactClockOnMediaPlaying && service.hasPlayingMedia()))
                    service.requestCompactClock()
            } else {
                service.closeClockOnActivity()
            }
        }
    }

    property var nativeClockCardIdleMonitor: IdleMonitor {
        enabled: service.useNativeIdleMonitor && service.clockCardEnabled
        timeout: Math.max(1, Number(service.idleClockTimeout) || 9)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor || !service.clockCardEnabled) return
            if (isIdle) {
                if (!service.idleConfigOpen && !service.clockOpen &&
                        !(service.compactClockOnMediaPlaying && service.hasPlayingMedia()))
                    service.openClock()
            } else {
                service.closeClockOnActivity()
            }
        }
    }

    property var nativeDimIdleMonitor: IdleMonitor {
        enabled: service.useNativeIdleMonitor && service.dimDisplayEnabled
        timeout: Math.max(1, Number(service.idleDimTimeout) || 15)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor) return
            if (isIdle) {
                if (service.dimDisplayEnabled && !service.hasPlayingMedia()) {
                    service.nativeDisplayDimmed = true
                    Quickshell.execDetached(["brightnessctl", "-s", "set", "10%"])
                }
            } else if (service.nativeDisplayDimmed) {
                service.nativeDisplayDimmed = false
                Quickshell.execDetached(["brightnessctl", "-r"])
            }
        }
    }

    property var nativeDisplayOffIdleMonitor: IdleMonitor {
        enabled: service.useNativeIdleMonitor
        timeout: Math.max(1, Number(service.idleDisplayOffTimeout) || 21)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor) return
            if (isIdle) {
                if (!service.hasPlayingMedia()) {
                    service.nativeDisplayOff = true
                    Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"disable\" })"])
                }
            } else if (service.nativeDisplayOff) {
                service.nativeDisplayOff = false
                Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"enable\" })"])
            }
        }
    }

    property var nativeLockIdleMonitor: IdleMonitor {
        enabled: service.useNativeIdleMonitor
        timeout: Math.max(1, Number(service.idleLockTimeout) || 26)
        respectInhibitors: true
        onIsIdleChanged: {
            if (!service.useNativeIdleMonitor) return
            if (isIdle && !service.hasPlayingMedia()) {
                Quickshell.execDetached(["bash", "-c", "pidof hyprlock >/dev/null || exec hyprlock"])
            }
        }
    }

    property var idleSettingsFile: FileView {
        id: idleSettingsFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/idle-settings.json"
        onLoaded: {
            if (service.useNativeIdleMonitor) {
                Quickshell.execDetached(["pkill", "-x", "hypridle"])
            }
        }
        onAdapterUpdated: {
            writeAdapter();
            service.idleApplyStatus = "Pending changes — press Apply";
        }
        onSaveFailed: function(error) {
            service.idleApplyStatus = "Could not save settings"
            console.warn("[IdleSettings] Save failed:", error)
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
            property bool autoHideAppSwitcherOnPointerLeave: false
            property int columnWidthSmall: 50
            property int columnWidthMedium: 69
            property int columnWidthLarge: 92
        }
    }

    property var switcherUiSettingsFile: FileView {
        id: switcherUiSettingsFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/switcher-ui.json"
        onAdapterUpdated: writeAdapter()
        onSaveFailed: function(error) {
            console.warn("[AppSwitcher] UI settings save failed:", error)
        }

        JsonAdapter {
            id: switcherUiSettings
            property bool showSystemControls: true
        }
    }

    property var pinnedAppsFile: FileView {
        id: pinnedAppsFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/pinned-apps.json"
        onAdapterUpdated: writeAdapter()
        onSaveFailed: function(error) { console.warn("[AppPins] Save failed:", error) }

        JsonAdapter {
            id: pinnedAppsStore
            property list<string> pinnedApps: []
        }
    }

    property var bluetoothSettingsFile: FileView {
        id: bluetoothSettingsFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/bluetooth-settings.json"
        onLoaded: {
            service.bluetoothSettingsReady = true
            service.attemptStartupBluetoothReconnect()
            service.refreshBluetooth()
        }
        onLoadFailed: function(error) {
            service.bluetoothSettingsReady = true
            service.attemptStartupBluetoothReconnect()
            service.refreshBluetooth()
        }
        onAdapterUpdated: {
            if (service.bluetoothSettingsReady) writeAdapter()
        }

        JsonAdapter {
            id: bluetoothSettings
            property string lastDeviceAddress: ""
            onLastDeviceAddressChanged: service.lastBluetoothDeviceAddress = lastDeviceAddress
        }
    }

    property var qNoteFile: FileView {
        id: qNoteFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/qnote.json"
        // Notes are small; finish writes before returning so a Quickshell
        // reload cannot cancel the latest note edit.
        blockWrites: true
        onLoaded: service.qNoteStorageReady = true
        onLoadFailed: function(error) {
            console.warn("[QNote] Load failed:", error)
            service.qNoteStorageReady = true
        }
        onAdapterUpdated: {
            if (service.qNoteStorageReady) writeAdapter()
        }
        onSaveFailed: function(error) {
            console.warn("[QNote] Save failed:", error)
        }

        JsonAdapter {
            id: qNoteStore
            property var notes: []
            property int currentIndex: 0
            property string noteText: ""
            property bool initialized: false
        }
    }

    property var clipboardHistoryFile: FileView {
        id: clipboardHistoryFile
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/clipboard-history.json"
        blockWrites: true
        onLoaded: {
            service.clipboardStorageReady = true
            service.rememberClipboardText(Quickshell.clipboardText)
        }
        onLoadFailed: function(error) {
            console.warn("[Clipboard] History load failed:", error)
            service.clipboardStorageReady = true
            service.rememberClipboardText(Quickshell.clipboardText)
        }
        onAdapterUpdated: {
            if (service.clipboardStorageReady) writeAdapter()
        }
        onSaveFailed: function(error) { console.warn("[Clipboard] History save failed:", error) }

        JsonAdapter {
            id: clipboardHistoryStore
            property var history: []
        }
    }

    property var qTextPickerCaptureProcess: Process {
        id: qTextPickerCaptureProcess
        command: [(Quickshell.env("HOME") || "") + "/.config/quickshell/bin/qtextpicker-capture"]
        running: false
        stdout: StdioCollector { id: qTextPickerCaptureOutput }
        stderr: StdioCollector { id: qTextPickerCaptureError }
        onExited: function(exitCode) {
            service.qTextPickerCapturing = false
            service.qTextPickerOpen = true
            if (service.qTextPickerCancelRequested) {
                service.qTextPickerCancelRequested = false
                service.qTextPickerStatus = "Selection cancelled."
                return
            }
            if (exitCode === 0) {
                service.qTextPickerResult = String(qTextPickerCaptureOutput.text || "").trim()
                service.qTextPickerStatus = service.qTextPickerResult
                    ? "Text captured. Review it, then copy if needed."
                    : "No text detected. " + String(qTextPickerCaptureError.text || "")
            } else {
                service.qTextPickerStatus = String(qTextPickerCaptureError.text || "").trim()
                    || (exitCode === 130 ? "Selection cancelled." : "Text capture failed.")
            }
        }
    }

    function flushQNoteSave() {
        if (qNoteStorageReady) qNoteFile.writeAdapter()
    }

    property var idleApplyProcess: Process {
        id: idleApplyProcess
        running: false
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0) {
                service.idleApplyStatus = "GTK/Qt theme saved; hypridle restarted"
            } else {
                service.idleApplyStatus = "Apply failed (exit " + exitCode + ")"
                console.warn("[IdleSettings] Apply script exited with code", exitCode, exitStatus)
            }
        }
        stderr: StdioCollector {
            onTextChanged: {
                if (text && text.trim().length > 0) console.warn("[IdleSettings]", text.trim())
            }
        }
    }

    function detectCompositor() {
        var envComp = (Quickshell.env("QS_COMPOSITOR") || "").toString().trim().toLowerCase();
        if (envComp === "niri" || envComp === "hyprland") {
            activeCompositor = envComp;
            return;
        }

        var niriSock = Quickshell.env("NIRI_SOCKET");
        var desktop = (Quickshell.env("XDG_CURRENT_DESKTOP") || "").toString().toLowerCase();
        var hyprSig = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE");

        if ((niriSock && niriSock !== "") || desktop.indexOf("niri") !== -1) {
            activeCompositor = "niri";
        } else if ((hyprSig && hyprSig !== "") || desktop.indexOf("hyprland") !== -1) {
            activeCompositor = "hyprland";
        } else {
            activeCompositor = "hyprland";
        }
    }

    function resolveAppIcon(appId, title) {
        if (!appId) appId = "";
        appId = appId.toString().trim();

        // The Sakura window class is not itself an installed icon name on
        // this system; the sakura.desktop entry uses terminal-tango.
        if (appId.toLowerCase().indexOf("sakura") !== -1) {
            var sakuraIcon = Quickshell.iconPath("terminal-tango");
            if (sakuraIcon && sakuraIcon.length > 0) return sakuraIcon;
        }

        // 1. Try DesktopEntries.heuristicLookup
        try {
            var entry = DesktopEntries.heuristicLookup(appId);
            if (entry && entry.icon) {
                var p = Quickshell.iconPath(entry.icon);
                if (p && p.length > 0) return p;
            }
        } catch(e) {}

        // 2. Direct icon lookup
        var pDirect = Quickshell.iconPath(appId);
        if (pDirect && pDirect.length > 0) return pDirect;

        var pLower = Quickshell.iconPath(appId.toLowerCase());
        if (pLower && pLower.length > 0) return pLower;

        // 3. Known mappings
        var lower = appId.toLowerCase();
        if (lower.indexOf("kitty") !== -1) return Quickshell.iconPath("kitty");
        if (lower.indexOf("thunar") !== -1) return Quickshell.iconPath("org.xfce.thunar") || Quickshell.iconPath("thunar");
        if (lower.indexOf("gedit") !== -1) return Quickshell.iconPath("org.gnome.gedit") || Quickshell.iconPath("gedit");
        if (lower.indexOf("firefox") !== -1) return Quickshell.iconPath("firefox");
        if (lower.indexOf("code") !== -1) return Quickshell.iconPath("code") || Quickshell.iconPath("visual-studio-code");

        // 4. Fallback
        return Quickshell.iconPath("application-x-executable") || Quickshell.iconPath("window") || "";
    }

    // Keep the Repeater model stable between compositor refreshes. In
    // particular, title-only updates are common while apps load or report
    // progress and should not destroy/recreate every clickable app icon.
    function sameWorkspaceList(currentList, nextList) {
        if (!currentList || currentList.length !== nextList.length) return false;
        for (var i = 0; i < nextList.length; i++) {
            var currentWorkspace = currentList[i];
            var nextWorkspace = nextList[i];
            if (String(currentWorkspace.id) !== String(nextWorkspace.id) ||
                    currentWorkspace.name !== nextWorkspace.name ||
                    currentWorkspace.windows.length !== nextWorkspace.windows.length)
                return false;
            for (var j = 0; j < nextWorkspace.windows.length; j++) {
                var currentWindow = currentWorkspace.windows[j];
                var nextWindow = nextWorkspace.windows[j];
                if (String(currentWindow.id) !== String(nextWindow.id) ||
                        currentWindow.appId !== nextWindow.appId ||
                        (!!nextWindow.appId && currentWindow.icon !== nextWindow.icon) ||
                        String(currentWindow.workspaceId) !== String(nextWindow.workspaceId) ||
                        currentWindow.workspaceName !== nextWindow.workspaceName ||
                        currentWindow.floating !== nextWindow.floating ||
                        currentWindow.focused !== nextWindow.focused)
                    return false;
            }
        }
        return true;
    }

    function publishWorkspaceList(nextList) {
        if (!sameWorkspaceList(workspaces, nextList))
            workspaces = nextList;
    }

    // Process for fetching window list
    property var fetchProcess: Process {
        id: fetchProc
        command: {
            if (service.activeCompositor === "niri") {
                return ["bash", "-c", "niri msg -j windows 2>/dev/null; echo '---SPLIT---'; niri msg -j workspaces 2>/dev/null"];
            } else {
                return ["bash", "-c", "hyprctl -j clients 2>/dev/null; echo '---SPLIT---'; hyprctl -j activewindow 2>/dev/null; echo '---ACTIVEWS---'; hyprctl -j activeworkspace 2>/dev/null"];
            }
        }
        running: false

        stdout: StdioCollector {
            onTextChanged: {
                if (!text || text.trim().length === 0) {
                    return;
                }

                try {
                    var parts = text.split("---SPLIT---");
                    var rawClients = parts[0] ? parts[0].trim() : "";
                    var rawExtra = parts[1] ? parts[1].trim() : "";

                    if (service.activeCompositor === "niri") {
                        parseNiri(rawClients, rawExtra);
                    } else {
                        var hyprParts = rawExtra.split("---ACTIVEWS---");
                        parseHyprland(rawClients, hyprParts[0] || "", hyprParts[1] || "");
                    }
                } catch(e) {
                    console.log("[WindowSwitcher] Error parsing windows:", e);
                }
            }
        }
        onExited: {
            service.isRefreshing = false;
            if (service.refreshPending) {
                service.refreshPending = false;
                service.refresh();
            }
        }
    }

    property var hyprlandEventSocket: Socket {
        id: hyprlandEventSocket
        path: {
            var runtimeDir = Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000";
            var signature = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "";
            return runtimeDir + "/hypr/" + signature + "/.socket2.sock";
        }
        connected: service.activeCompositor === "hyprland"
            && !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
        parser: SplitParser {
            splitMarker: "\n"
            onRead: function(data) { service.handleHyprlandEvent(data); }
        }
        onConnectionStateChanged: {
            if (connected) service.refresh();
        }
    }

    property var wallpaperSelectorConnections: Connections {
        target: service.wallpaperService
        function onSelectorOpenChanged() {
            // Disabled for test: keep CompactClock open when WallpaperSelector opens
            // if (service.wallpaperService && service.wallpaperService.selectorOpen)
            //     service.cancelCompactClockForAppPanels()
        }
    }

    function parseHyprland(clientsJson, activeJson, activeWorkspaceJson) {
        if (!clientsJson) return;
        var clients = JSON.parse(clientsJson);
        var activeAddr = "";
        try {
            if (activeJson) {
                var act = JSON.parse(activeJson);
                activeAddr = act.address || "";
            }
        } catch(e) {}

        service.activeWindowId = activeAddr;
        var activeWorkspace = activeWorkspaceJson ? JSON.parse(activeWorkspaceJson) : {};
        service.activeWorkspaceId = activeWorkspace.id !== undefined ? String(activeWorkspace.id) : "";
        var activeWorkspaceWindowCount = 0;
        if (service.activeWorkspaceId) {
            for (var activeIndex = 0; activeIndex < clients.length; activeIndex++) {
                var clientWorkspace = clients[activeIndex].workspace;
                if (clientWorkspace && String(clientWorkspace.id) === service.activeWorkspaceId)
                    activeWorkspaceWindowCount++;
            }
            updateEmptyWorkspaceAction(activeWorkspaceWindowCount === 0);
        }

        var wsMap = {};
        for (var i = 0; i < clients.length; i++) {
            var c = clients[i];
            if (!c.workspace || c.workspace.id === undefined) continue;
            var wsId = c.workspace.id;
            var wsName = c.workspace.name || wsId.toString();

            if (!wsMap[wsId]) {
                wsMap[wsId] = {
                    id: wsId,
                    name: wsName,
                    windows: []
                };
            }

            var appId = c.class || c.initialClass || "";
            var icon = resolveAppIcon(appId, c.title);

            wsMap[wsId].windows.push({
                id: c.address,
                title: c.title || "Window",
                appId: appId,
                icon: icon,
                workspaceId: wsId,
                workspaceName: wsName,
                floating: !!c.floating,
                x: (c.at && c.at.length > 0) ? c.at[0] : 0,
                y: (c.at && c.at.length > 1) ? c.at[1] : 0,
                width: (c.size && c.size.length > 0) ? c.size[0] : 0,
                height: (c.size && c.size.length > 1) ? c.size[1] : 0,
                focused: c.address === activeAddr
            });
        }

        var wsList = [];
        var keys = Object.keys(wsMap);
        for (var k = 0; k < keys.length; k++) {
            var ws = wsMap[keys[k]];
            if (ws.windows.length === 0) continue; // Exclude empty workspaces

            // SORT BY LAYOUT POSITION: x (at[0]) then y (at[1])
            ws.windows.sort(function(a, b) {
                if (a.x !== b.x) return a.x - b.x;
                return a.y - b.y;
            });

            wsList.push(ws);
        }

        wsList.sort(function(a, b) {
            return a.id - b.id;
        });

        publishWorkspaceList(wsList);
    }

    function parseNiri(windowsJson, workspacesJson) {
        if (!windowsJson) return;
        var windows = JSON.parse(windowsJson);
        var focusedWorkspaceId = "";
        var workspaces = workspacesJson ? JSON.parse(workspacesJson) : [];
        for (var workspaceIndex = 0; workspaceIndex < workspaces.length; workspaceIndex++) {
            if (workspaces[workspaceIndex].is_focused) {
                focusedWorkspaceId = String(workspaces[workspaceIndex].id);
                break;
            }
        }
        service.activeWorkspaceId = focusedWorkspaceId;
        service.activeWindowId = "";
        var focusedWorkspaceWindowCount = 0;
        for (var windowIndex = 0; windowIndex < windows.length; windowIndex++) {
            if (String(windows[windowIndex].workspace_id) === focusedWorkspaceId)
                focusedWorkspaceWindowCount++;
        }
        if (focusedWorkspaceId)
            updateEmptyWorkspaceAction(focusedWorkspaceWindowCount === 0);

        var wsMap = {};

        for (var i = 0; i < windows.length; i++) {
            var w = windows[i];
            var wsId = w.workspace_id || 1;
            if (!wsMap[wsId]) {
                wsMap[wsId] = {
                    id: wsId,
                    name: wsId.toString(),
                    windows: []
                };
            }

            var colIdx = 0;
            var rowIdx = 0;
            if (w.layout && w.layout.pos_in_scrolling_layout) {
                colIdx = w.layout.pos_in_scrolling_layout[0] || 0;
                rowIdx = w.layout.pos_in_scrolling_layout[1] || 0;
            } else if (w.layout && w.layout.tile_pos_in_workspace_view) {
                colIdx = w.layout.tile_pos_in_workspace_view[0] || 0;
                rowIdx = w.layout.tile_pos_in_workspace_view[1] || 0;
            }

            var appId = w.app_id || "";
            var icon = resolveAppIcon(appId, w.title);

            if (w.is_focused) {
                service.activeWindowId = w.id.toString();
            }

            wsMap[wsId].windows.push({
                id: w.id,
                title: w.title || "Window",
                appId: appId,
                icon: icon,
                workspaceId: wsId,
                workspaceName: wsId.toString(),
                floating: !!w.is_floating,
                x: colIdx,
                y: rowIdx,
                width: (w.layout && w.layout.window_size) ? w.layout.window_size[0] : 0,
                height: (w.layout && w.layout.window_size) ? w.layout.window_size[1] : 0,
                focused: !!w.is_focused
            });
        }

        var wsList = [];
        var keys = Object.keys(wsMap);
        for (var k = 0; k < keys.length; k++) {
            var ws = wsMap[keys[k]];
            if (ws.windows.length === 0) continue; // Exclude empty workspaces

            // SORT BY LAYOUT POSITION: column index (x), then row (y)
            ws.windows.sort(function(a, b) {
                if (a.x !== b.x) return a.x - b.x;
                return a.y - b.y;
            });

            wsList.push(ws);
        }

        wsList.sort(function(a, b) {
            return a.id - b.id;
        });

        publishWorkspaceList(wsList);
    }

    function refresh() {
        if (isRefreshing) {
            refreshPending = true;
            return;
        }
        isRefreshing = true;
        detectCompositor();
        fetchProc.running = true;
    }

    function handleHyprlandEvent(eventData) {
        var eventName = String(eventData || "").split(">>")[0];
        var updateEvents = [
            "workspace", "workspacev2", "focusedmon", "focusedmonv2",
            "openwindow", "closewindow", "movewindow", "movewindowv2",
            "activewindow", "activewindowv2",
            "changefloatingmode", "createworkspace", "createworkspacev2",
            "destroyworkspace", "destroyworkspacev2"
        ];
        if (updateEvents.indexOf(eventName) !== -1)
            refresh();
    }

    function updateEmptyWorkspaceAction(isEmpty) {
        if (!activeWorkspaceId) return;
        if (!isEmpty) {
            var wasEmpty = activeWorkspaceEmpty;
            activeWorkspaceEmpty = false;
            lastEmptyWorkspaceKey = "";
            pendingEmptyWorkspaceClose = "";
            if (wasEmpty) {
                if (emptyWorkspaceAction === "switcher") closeSwitcher(true, true);
                else if (emptyWorkspaceAction === "clock") requestClockClose(true);
                else if (emptyWorkspaceAction === "calendar") closeCalendar(true);
            }
            return;
        }
        activeWorkspaceEmpty = true;

        var key = activeCompositor + ":" + activeWorkspaceId;
        var moduleAlreadyOpenOrPending =
            (emptyWorkspaceAction === "switcher" && open) ||
            (emptyWorkspaceAction === "clock" && (clockOpen || clockOpenTimer.running)) ||
            (emptyWorkspaceAction === "calendar" && (calendarOpen || calendarPending || calendarTimer.running));
        if (lastEmptyWorkspaceKey === key && moduleAlreadyOpenOrPending) return;

        if (appMenuOpen || appMenuPending || gDictCalcOpen || qSysMonOpen || calendarOpen || calendarPending ||
                clockOpen || clockOpenTimer.running || calendarTimer.running || idleConfigOpen || compactClockOpen || compactClockPending)
            return;

        if (emptyWorkspaceAction !== "switcher" && open)
            closeSwitcher(true, true);

        lastEmptyWorkspaceKey = key;

        if (emptyWorkspaceAction === "clock")
            openClock(true);
        else if (emptyWorkspaceAction === "switcher")
            openSwitcher();
        else if (emptyWorkspaceAction === "calendar")
            openCalendar();
    }

    function emptyWorkspaceComponentIsPinned(component) {
        return activeWorkspaceEmpty && emptyWorkspaceAction === component;
    }

    function selectEmptyWorkspaceAction(action) {
        var previous = emptyWorkspaceAction;
        emptyWorkspaceAction = String(action || "none");
        pendingEmptyWorkspaceClose = "";
        if (activeWorkspaceEmpty && previous !== emptyWorkspaceAction) {
            if (previous === "switcher") closeSwitcher(true, true);
            else if (previous === "clock") requestClockClose(true);
            else if (previous === "calendar") closeCalendar(true);
            lastEmptyWorkspaceKey = "";
            if (!idleConfigOpen) updateEmptyWorkspaceAction(true);
            emptyWorkspaceSelectionTimer.restart();
        }
    }

    function refreshEmptyWorkspaceActionSelection() {
        if (!activeWorkspaceEmpty) return;
        lastEmptyWorkspaceKey = "";
        updateEmptyWorkspaceAction(true);
        emptyWorkspaceSelectionTimer.restart();
    }

    // Keep the app list fresh while open, but poll less often while closed so
    // empty-workspace actions still notice workspace changes without constant
    // compositor polling.
    property var refreshTimer: Timer {
        interval: service.open || service.emptyWorkspaceAction !== "none" ? 500 : 5000
        repeat: true
        running: (service.open || service.clockOpen || service.emptyWorkspaceAction !== "none") &&
            (service.emptyWorkspaceAction !== "none" || service.activeCompositor !== "hyprland" || !hyprlandEventSocket.connected)
        onTriggered: {
            service.refresh();
        }
    }

    // All visible clock surfaces share one-second time updates and separator blink.
    property var clockTimer: Timer {
        interval: 1000
        repeat: true
        running: service.open || service.clockOpen || service.compactClockOpen || service.calendarOpen
        onTriggered: {
            service.clockNow = new Date()
            service.clockTickCount++
            service.clockColonVisible = !service.clockColonVisible
        }
    }

    property var volumeOsdTimer: Timer {
        interval: 1400
        repeat: false
        onTriggered: service.volumeOsdVisible = false
    }

    property var volumeReadTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: if (!volumeReadProcess.running) volumeReadProcess.running = true
    }

    property var volumeReadProcess: Process {
        id: volumeReadProcess
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var output = String(text || "")
                var match = output.match(/Volume:\s*([0-9.]+)/)
                if (match) service.volumePercent = Math.max(0, Math.min(100, Math.round(Number(match[1]) * 100)))
                service.volumeMuted = output.indexOf("[MUTED]") !== -1
            }
        }
    }

    property var brightnessOsdTimer: Timer {
        interval: 2400
        repeat: false
        onTriggered: service.brightnessOsdVisible = false
    }

    property var brightnessReadTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: if (!brightnessReadProcess.running) brightnessReadProcess.running = true
    }

    property var brightnessReadProcess: Process {
        id: brightnessReadProcess
        command: ["brightnessctl", "-m"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var lines = String(text || "").trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var fields = lines[i].split(",")
                    if (fields.length < 4) continue
                    var value = parseInt(String(fields[3]).replace("%", ""))
                    if (!isNaN(value)) service.brightnessPercent = Math.max(0, Math.min(100, value))
                }
            }
        }
    }

    property var networkReadProcess: Process {
        id: networkReadProcess
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device", "status"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var lines = String(text || "").trim().split("\n")
                var connected = false
                for (var i = 0; i < lines.length; i++) {
                    var fields = lines[i].split(":")
                    if (fields.length < 3) continue
                    var type = fields[1].toLowerCase()
                    var state = fields.slice(2).join(":").toLowerCase()
                    if ((type === "wifi" || type === "ethernet") && state.indexOf("connected") === 0) {
                        connected = true
                        break
                    }
                }
                service.networkConnected = connected
            }
        }
    }

    property var networkRefreshTimer: Timer {
        interval: 5000
        repeat: true
        running: service.open && service.showSwitcherSystemControls
        onTriggered: service.refreshNetwork()
    }

    property var bluetoothRefreshProcess: Process {
        id: bluetoothRefreshProcess
        command: ["bash", "-c", "(printf 'show\\ndevices\\nquit\\n' | timeout 2s bluetoothctl 2>&1); printf '\\n__QS_PAIRED_DEVICES__\\n'; (printf 'devices Paired\\nquit\\n' | timeout 2s bluetoothctl 2>&1); printf '\\n__QS_CONNECTED_DEVICES__\\n'; (printf 'devices Connected\\nquit\\n' | timeout 2s bluetoothctl 2>&1)"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var output = String(text || "")
                service.bluetoothDaemonReady = /Powered:/i.test(output)
                service.bluetoothPowered = /Powered:\s*yes/i.test(output)
                var pairedMarker = output.indexOf("__QS_PAIRED_DEVICES__")
                var connectedMarker = output.indexOf("__QS_CONNECTED_DEVICES__")
                var pairedLines = pairedMarker >= 0
                    ? output.substring(pairedMarker + "__QS_PAIRED_DEVICES__".length,
                        connectedMarker >= 0 ? connectedMarker : output.length).split("\n") : []
                var pairedAddresses = {}
                for (var p = 0; p < pairedLines.length; p++) {
                    var pairedOffset = pairedLines[p].indexOf("Device ")
                    if (pairedOffset < 0) continue
                    var pairedFields = pairedLines[p].substring(pairedOffset + 7).trim()
                    var pairedAddress = pairedFields.substring(0, 17).toUpperCase()
                    if (/^[0-9A-F:]{17}$/i.test(pairedAddress)) pairedAddresses[pairedAddress] = true
                }
                var connectedLines = connectedMarker >= 0
                    ? output.substring(connectedMarker + "__QS_CONNECTED_DEVICES__".length).split("\n") : []
                var connectedAddresses = {}
                for (var c = 0; c < connectedLines.length; c++) {
                    var connectedOffset = connectedLines[c].indexOf("Device ")
                    if (connectedOffset < 0) continue
                    var connectedFields = connectedLines[c].substring(connectedOffset + 7).trim()
                    var connectedAddress = connectedFields.substring(0, 17).toUpperCase()
                    if (/^[0-9A-F:]{17}$/i.test(connectedAddress)) connectedAddresses[connectedAddress] = true
                }
                var lines = (pairedMarker >= 0 ? output.substring(0, pairedMarker) : output).split("\n")
                var devices = []
                var seen = {}
                for (var i = 0; i < lines.length; i++) {
                    var deviceOffset = lines[i].indexOf("Device ")
                    if (deviceOffset < 0) continue
                    var fields = lines[i].substring(deviceOffset + 7).trim()
                    var address = fields.substring(0, 17).toUpperCase()
                    var name = fields.substring(17).trim()
                    if (!/^[0-9A-F:]{17}$/i.test(address) || !name) continue
                    if (seen[address]) continue
                    seen[address] = true
                    devices.push({
                        address: address,
                        name: name,
                        paired: pairedAddresses[address] === true,
                        connected: connectedAddresses[address] === true
                    })
                }
                service.bluetoothDevices = devices
                service.bluetoothConnected = devices.some(function(device) { return device.connected })
                if (/No default controller/i.test(output))
                    service.bluetoothMessage = "No Bluetooth adapter found"
                else if (service.bluetoothDaemonReady)
                    service.bluetoothMessage = ""
                else if (output.indexOf("Waiting to connect to bluetoothd") !== -1)
                    service.bluetoothMessage = "Bluetooth service is inactive"
            }
        }
        onExited: function(exitCode, exitStatus) {
            if (!service.bluetoothDaemonReady && !service.bluetoothMessage)
                service.bluetoothMessage = exitCode === 124 ? "Bluetooth service is not responding" : "Could not query Bluetooth adapter"
            if (service.bluetoothDaemonReady && service.bluetoothPowerAfterServiceStart) {
                service.bluetoothPowerAfterServiceStart = false
                service.runBluetoothCommand(["power", "on"], "Turning Bluetooth on…")
            }
            if (service.bluetoothScanOnOpen && service.bluetoothDaemonReady) {
                service.bluetoothScanOnOpen = false
                service.scanBluetooth()
            }
            service.attemptStartupBluetoothReconnect()
        }
    }

    property var bluetoothScanProcess: Process {
        id: bluetoothScanProcess
        command: ["timeout", "10s", "bluetoothctl", "--timeout", "8", "scan", "on"]
        running: false
        onRunningChanged: service.bluetoothScanning = running
        onExited: function(exitCode, exitStatus) {
            service.bluetoothScanning = false
            service.refreshBluetooth()
            if (exitCode !== 0 && !service.bluetoothMessage)
                service.bluetoothMessage = "Bluetooth scan failed"
        }
    }

    property var bluetoothCommandProcess: Process {
        id: bluetoothCommandProcess
        command: []
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var output = String(text || "").trim()
                if (output) {
                    service.bluetoothCommandOutput = output
                    service.bluetoothMessage = output.split("\n").slice(-2).join(" ")
                }
            }
        }
        stderr: StdioCollector {
            onTextChanged: {
                var output = String(text || "").trim()
                if (output) {
                    service.bluetoothCommandOutput = output
                    service.bluetoothMessage = output.split("\n").slice(-2).join(" ")
                }
            }
        }
        onExited: function(exitCode, exitStatus) {
            var repairAddress = service.bluetoothRepairAddress
            var pairAddress = service.bluetoothConnectAfterPairAddress
            var commandOutput = String(service.bluetoothCommandOutput || "")
            service.bluetoothRepairAddress = ""
            if (repairAddress) {
                if (exitCode === 0) {
                    Qt.callLater(function() {
                        if (service.bluetoothCommandProcess.running) {
                            service.bluetoothConnectAfterPairAddress = ""
                            service.bluetoothMessage = "A Bluetooth command is already running"
                            return
                        }
                        service.runBluetoothCommand(["pair", repairAddress], "Pairing again with " + repairAddress + "…")
                    })
                    return
                }
                service.bluetoothConnectAfterPairAddress = ""
                service.bluetoothMessage = "Could not remove the existing pairing"
            }
            if (pairAddress) {
                service.bluetoothConnectAfterPairAddress = ""
                if (exitCode === 0 && !/failed|error|not available|not ready/i.test(commandOutput)) {
                    Qt.callLater(function() {
                        service.connectBluetooth(pairAddress)
                    })
                    return
                }
            }
            if (exitCode === 124)
                service.bluetoothMessage = "Bluetooth command timed out"
            else if (exitCode !== 0 && !service.bluetoothCommandOutput)
                service.bluetoothMessage = "Bluetooth command failed (" + exitCode + ")"
            else if (exitCode === 0 && !service.bluetoothCommandOutput)
                service.bluetoothMessage = "Command completed"
            service.bluetoothRefreshTimer.restart()
        }
    }

    property var bluetoothServiceRetryTimer: Timer {
        interval: 1800
        repeat: false
        onTriggered: service.refreshBluetooth()
    }

    property var bluetoothServiceStartProcess: Process {
        id: bluetoothServiceStartProcess
        command: ["pkexec", "systemctl", "start", "bluetooth.service"]
        running: false
        stderr: StdioCollector {
            onTextChanged: {
                var output = String(text || "").trim()
                if (output) service.bluetoothMessage = output
            }
        }
        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0) {
                service.bluetoothPowerAfterServiceStart = false
                if (!service.bluetoothMessage || service.bluetoothMessage.indexOf("Requesting Bluetooth service") === 0)
                    service.bluetoothMessage = "Could not start Bluetooth service"
            } else {
                service.bluetoothMessage = "Bluetooth service started"
            }
            service.bluetoothServiceRetryTimer.restart()
        }
    }

    property var bluetoothRefreshTimer: Timer {
        interval: 3000
        repeat: true
        running: service.bluetoothOpen
        onTriggered: service.refreshBluetooth()
    }

    function openSwitcher() {
        // cancelCompactClockForAppPanels();
        appSwitcherHovered = false;
        appSwitcherClosePending = false;
        detectCompositor();
        workspaces = [];
        activeWindowId = "";
        refresh();
        if (showSwitcherSystemControls) {
            refreshNetwork();
            if (!brightnessReadProcess.running) brightnessReadProcess.running = true;
            refreshBluetooth();
        }
        open = true;
    }

    function toggleBottomSwitcher() {
        if (open) closeSwitcher(true);
        else openSwitcher();
    }

    function refreshNetwork() {
        if (!networkReadProcess.running) networkReadProcess.running = true
    }

    function cancelCompactClockForAppPanels() {
        compactClockOpenTimer.stop();
        compactClockPending = false;
        closeCompactClock();
    }

    function closeSwitcher(force, allowPinnedClose) {
        if (allowPinnedClose !== true && emptyWorkspaceComponentIsPinned("switcher")) {
            pendingEmptyWorkspaceClose = "switcher";
            return false;
        }
        if (open && appSwitcherHovered && force !== true) {
            appSwitcherClosePending = true;
            return false;
        }
        open = false;
        appSwitcherClosePending = false;
        appSwitcherHovered = false;
        hoveredWindow = null;
        return true;
    }

    function toggle() {
        if (open) {
            closeSwitcher(true);
        } else {
            openSwitcher();
        }
    }

    function focusWindow(win, keepSwitcherOpen) {
        if (!win || win.id === undefined) return;

        if (activeCompositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", win.id.toString()]);
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ window = \"address:" + win.id + "\" })"]);
        }
        if (keepSwitcherOpen !== true) closeSwitcher(true);
    }

    function focusNotificationSender(notification) {
        if (!notification) return;
        pendingNotificationSender = {
            desktopEntry: String(notification.desktopEntry || ""),
            appName: String(notification.appName || "")
        };
        refresh();
        notificationFocusTimer.restart();
    }

    function resolveNotificationSender(notification) {
        if (!notification) return;
        var senderId = String(notification.desktopEntry || "").toLowerCase();
        var senderName = String(notification.appName || "").toLowerCase();
        var normalizedSender = senderId.endsWith(".desktop") ? senderId : senderId + ".desktop";
        var match = null;
        for (var i = 0; i < workspaces.length && !match; i++) {
            var windows = workspaces[i].windows || [];
            for (var j = 0; j < windows.length; j++) {
                var win = windows[j];
                var app = String(win.appId || "").toLowerCase();
                var entry = appEntryForWindow(win);
                var entryId = entry ? normalizedDesktopEntryId(entry.id).toLowerCase() : "";
                if ((normalizedSender !== ".desktop" && (entryId === normalizedSender || app === senderId || app + ".desktop" === normalizedSender)) ||
                    (senderName && (app === senderName || String(win.title || "").toLowerCase() === senderName))) {
                    match = win;
                    break;
                }
            }
        }
        if (match) {
            focusWindow(match);
            return;
        }

        var launchId = senderId;
        if (!launchId && senderName) {
            var senderEntry = null;
            try { senderEntry = DesktopEntries.heuristicLookup(senderName); } catch (e) {}
            if (senderEntry && senderEntry.id) launchId = String(senderEntry.id);
        }
        if (launchId) {
            if (!launchId.endsWith(".desktop")) launchId += ".desktop";
            Quickshell.execDetached(["gtk-launch", launchId]);
        }
    }

    property var notificationFocusTimer: Timer {
        interval: 650
        repeat: false
        onTriggered: {
            var pending = service.pendingNotificationSender;
            service.pendingNotificationSender = null;
            service.resolveNotificationSender(pending);
        }
    }

    property string defaultBrowserDesktopId: ""

    property var defaultBrowserProcess: Process {
        command: ["xdg-settings", "get", "default-web-browser"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var value = String(data || "").trim().toLowerCase();
                if (value) service.defaultBrowserDesktopId = value;
            }
        }
    }

    property var browserFocusTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: service.focusBrowserWindow()
    }

    function isBrowserWindow(win) {
        if (!win) return false;
        var app = String(win.appId || "").toLowerCase();
        var entry = appEntryForWindow(win);
        var entryId = entry ? normalizedDesktopEntryId(entry.id).toLowerCase() : "";
        var browserId = defaultBrowserDesktopId;
        if (browserId) {
            var browserBase = browserId.replace(/\.desktop$/, "");
            if (entryId === browserId || app === browserBase || app + ".desktop" === browserId)
                return true;
        }
        var knownBrowsers = [
            "helium", "firefox", "chromium", "google-chrome", "brave-browser",
            "vivaldi", "zen", "librewolf", "epiphany", "floorp", "microsoft-edge"
        ];
        for (var i = 0; i < knownBrowsers.length; i++) {
            if (app.indexOf(knownBrowsers[i]) !== -1) return true;
        }
        return false;
    }

    function focusBrowserWindow() {
        for (var i = 0; i < workspaces.length; i++) {
            var windows = workspaces[i].windows || [];
            for (var j = 0; j < windows.length; j++) {
                if (isBrowserWindow(windows[j])) {
                    focusWindow(windows[j], true);
                    return true;
                }
            }
        }
        return false;
    }

    function openUrlAndFocusBrowser(url) {
        if (!url) return;
        Qt.openUrlExternally(url);
        if (!focusBrowserWindow()) {
            refresh();
        }
        browserFocusTimer.restart();
    }

    function closeWindow(win) {
        if (!win || win.id === undefined || win.id === null) return;
        var id = win.id.toString();

        if (activeCompositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "close-window", "--id", id]);
        } else {
            var escapedId = id.replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.window.close({ window = \"address:" + escapedId + "\" })"]);
        }
    }

    function setWindowColumnWidth(win, percent) {
        if (!win || win.id === undefined || win.id === null) return;
        var id = String(win.id);
        var value = Math.max(10, Math.min(100, Number(percent)));
        if (activeCompositor === "niri") {
            // Niri's column-width action applies to the focused window.
            Quickshell.execDetached(["bash", "-c", "niri msg action focus-window --id \"$1\" && niri msg action set-column-width \"$2%\"", "qs-column-width", id, String(value)]);
        } else {
            // Hyprland's scrolling layout resizes the currently focused column
            // through colresize; this does not change focus or move the pointer.
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.layout(\"colresize " + String(value / 100) + "\")"]);
        }
    }

    function moveWindowByColumns(win, steps) {
        if (!win || win.id === undefined || win.id === null) return;
        var count = Math.min(100, Math.abs(Math.trunc(Number(steps) || 0)));
        if (count === 0) return;
        var direction = Number(steps) > 0 ? "right" : "left";
        var id = String(win.id);

        if (activeCompositor === "niri") {
            if (!/^\d+$/.test(id)) return;
            var niriScript = "niri msg action focus-window --id \"$1\" && for ((i=0; i<" + count + "; i++)); do niri msg action move-column-" + direction + " || exit; done";
            Quickshell.execDetached(["bash", "-c", niriScript, "qscrollite-reorder", id]);
            return;
        }

        if (!/^0x[0-9a-f]+$/i.test(id)) return;
        var layoutDirection = direction === "right" ? "r" : "l";
        var focusCommand = "hyprctl dispatch 'hl.dsp.focus({ window = \"address:" + id + "\" })'";
        var swapCommand = "hyprctl dispatch 'hl.dsp.layout(\"swapcol " + layoutDirection + "\")'";
        var hyprScript = focusCommand + " && for ((i=0; i<" + count + "; i++)); do " + swapCommand + " || exit; done";
        Quickshell.execDetached(["bash", "-c", hyprScript]);
    }

    function toggleWindowFullscreen(win) {
        if (!win || win.id === undefined || win.id === null) return;
        var id = String(win.id);
        if (activeCompositor === "niri") {
            Quickshell.execDetached(["bash", "-c", "niri msg action focus-window --id \"$1\" && niri msg action fullscreen-window", "qs-fullscreen", id]);
        } else {
            var escapedId = id.replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.window.fullscreen({ window = \"address:" + escapedId + "\", action = \"toggle\" })"]);
        }
    }

    function launchAppForWindow(win) {
        if (!win) return;
        var entry = null;
        try { entry = DesktopEntries.heuristicLookup(win.appId || win.title || ""); } catch (e) {}
        if (!entry || !entry.id) return;
        var id = String(entry.id);
        if (!id.endsWith(".desktop")) id += ".desktop";
        Quickshell.execDetached(["gtk-launch", id]);
    }

    function appEntryForWindow(win) {
        if (!win) return null;
        try { return DesktopEntries.heuristicLookup(win.appId || win.title || ""); } catch (e) { return null; }
    }

    function normalizedDesktopEntryId(id) {
        var value = String(id || "").trim();
        if (value && !value.endsWith(".desktop")) value += ".desktop";
        return value;
    }

    function pinnedAppIsRunning(id) {
        var targetId = normalizedDesktopEntryId(id).toLowerCase();
        if (!targetId) return false;
        for (var i = 0; i < workspaces.length; i++) {
            var windows = workspaces[i].windows || [];
            for (var j = 0; j < windows.length; j++) {
                var entry = appEntryForWindow(windows[j]);
                if (entry && normalizedDesktopEntryId(entry.id).toLowerCase() === targetId) return true;
                if (normalizedDesktopEntryId(windows[j].appId).toLowerCase() === targetId) return true;
            }
        }
        return false;
    }

    function launchPinnedApp(id) {
        var entryId = normalizedDesktopEntryId(id);
        if (entryId) Quickshell.execDetached(["gtk-launch", entryId]);
    }

    function unpinApp(id) {
        var targetId = normalizedDesktopEntryId(id).toLowerCase();
        if (!targetId) return;
        var updated = pinnedApps.slice(0);
        for (var i = updated.length - 1; i >= 0; i--) {
            if (normalizedDesktopEntryId(updated[i]).toLowerCase() === targetId)
                updated.splice(i, 1);
        }
        pinnedApps = updated;
    }

    function isWindowAppPinned(win) {
        var entry = appEntryForWindow(win);
        if (!entry || !entry.id) return false;
        var appId = String(entry.id);
        if (!appId.endsWith(".desktop")) appId += ".desktop";
        return pinnedApps.indexOf(appId) >= 0;
    }

    function toggleWindowAppPinned(win) {
        var entry = appEntryForWindow(win);
        if (!entry || !entry.id) return;
        var appId = String(entry.id);
        if (!appId.endsWith(".desktop")) appId += ".desktop";
        var updated = pinnedApps.slice(0);
        var index = updated.indexOf(appId);
        if (index >= 0) updated.splice(index, 1);
        else updated.push(appId);
        pinnedApps = updated;
    }

    function reorderPinnedApps(sourceId, targetId, insertAfter) {
        var sourceKey = normalizedDesktopEntryId(sourceId).toLowerCase();
        var targetKey = normalizedDesktopEntryId(targetId).toLowerCase();
        if (!sourceKey || !targetKey || sourceKey === targetKey) return;

        var updated = pinnedApps.slice(0);
        var sourceIndex = -1;
        for (var i = 0; i < updated.length; i++) {
            if (normalizedDesktopEntryId(updated[i]).toLowerCase() === sourceKey) {
                sourceIndex = i;
                break;
            }
        }
        if (sourceIndex < 0) return;

        var sourceEntry = updated.splice(sourceIndex, 1)[0];
        var targetIndex = -1;
        for (var j = 0; j < updated.length; j++) {
            if (normalizedDesktopEntryId(updated[j]).toLowerCase() === targetKey) {
                targetIndex = j;
                break;
            }
        }
        if (targetIndex < 0) return;
        updated.splice(targetIndex + (insertAfter ? 1 : 0), 0, sourceEntry);
        pinnedApps = updated;
    }

    function closeAppWindows(win) {
        if (!win || !win.appId) return;
        var appId = String(win.appId).toLowerCase();
        for (var i = 0; i < workspaces.length; i++) {
            var windows = workspaces[i].windows || [];
            for (var j = 0; j < windows.length; j++) {
                if (String(windows[j].appId || "").toLowerCase() === appId) closeWindow(windows[j]);
            }
        }
    }

    function switchWorkspace(workspaceId) {
        if (workspaceId === undefined || workspaceId === null) return;
        var id = workspaceId.toString();
        if (!id) return;

        if (activeCompositor === "niri") {
            var niriId = Number(id);
            if (!isFinite(niriId)) return;
            var request = JSON.stringify({ Action: { FocusWorkspace: { reference: { Id: niriId } } } });
            Quickshell.execDetached(["bash", "-c", "printf '%s\\n' '" + request + "' | niri msg raw-request"]);
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "workspace", id]);
        }
        closeSwitcher(true);
    }

    function nextWorkspace() {
        if (activeCompositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-down"]);
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = \"+1\" })"]);
        }
        closeSwitcher(true);
    }

    function reloadHyprlandConfig() {
        Quickshell.execDetached(["hyprctl", "reload"]);
    }

    function restartQuickshell() {
        var home = (Quickshell.env("HOME") || "").toString();
        Quickshell.execDetached(["bash", home + "/.config/quickshell/bin/qs-ctl", "restart"]);
    }

    function openVolumeControl() {
        Quickshell.execDetached(["pavucontrol"]);
    }

    function showVolumeOsd() {
        volumeOsdVisible = true;
        volumeOsdTimer.restart();
        volumeReadTimer.restart();
    }

    function adjustVolume(direction) {
        var change = direction > 0 ? "5%+" : "5%-";
        Quickshell.execDetached(["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", change]);
        showVolumeOsd();
    }

    function toggleVolumeMute() {
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        volumeMuted = !volumeMuted;
        showVolumeOsd();
    }

    function showBrightnessOsd() {
        brightnessOsdVisible = true
        brightnessOsdTimer.restart()
        brightnessReadTimer.restart()
    }

    function adjustBrightness(direction) {
        var change = direction > 0 ? "5%+" : "5%-"
        Quickshell.execDetached(["brightnessctl", "-e4", "-n2", "set", change])
        showBrightnessOsd()
    }

    function setBrightness(value) {
        var percent = Math.max(1, Math.min(100, Math.round(value)))
        Quickshell.execDetached(["brightnessctl", "-e4", "-n2", "set", percent + "%"])
        brightnessPercent = percent
        showBrightnessOsd()
    }

    function toggleBluetooth() {
        setBluetoothPower(!bluetoothPowered);
    }

    function openBluetoothManager() {
        bluetoothOpen = true;
        bluetoothScanOnOpen = true;
        bluetoothMessage = "Looking for nearby devices…";
        refreshBluetooth();
    }

    function closeBluetoothManager() {
        bluetoothOpen = false;
        if (bluetoothScanProcess.running) {
            bluetoothScanProcess.running = false;
            Quickshell.execDetached(["bluetoothctl", "scan", "off"]);
        }
        bluetoothScanning = false;
    }

    function refreshBluetooth() {
        if (!bluetoothRefreshProcess.running)
            bluetoothRefreshProcess.running = true;
    }

    function attemptStartupBluetoothReconnect() {
        if (startupBluetoothReconnectChecked || !bluetoothSettingsReady || bluetoothRefreshProcess.running)
            return
        if (!bluetoothDaemonReady || !bluetoothPowered) return
        startupBluetoothReconnectChecked = true
        var address = String(lastBluetoothDeviceAddress || "").trim().toUpperCase()
        if (!/^[0-9A-F]{2}(:[0-9A-F]{2}){5}$/.test(address)) return
        var device = bluetoothDevices.find(function(item) { return item.address === address })
        if (device && device.connected) return
        connectBluetooth(address)
    }

    function scanBluetooth() {
        if (!bluetoothDaemonReady) {
            bluetoothMessage = "Start the Bluetooth service before scanning"
            return
        }
        if (!bluetoothPowered) {
            bluetoothMessage = "Turn Bluetooth on before scanning"
            return
        }
        if (!bluetoothScanProcess.running) {
            bluetoothMessage = "Scanning for nearby devices…";
            bluetoothScanProcess.running = true;
        }
    }

    function runBluetoothCommand(args, message) {
        bluetoothMessage = message || ""
        if (bluetoothCommandProcess.running) {
            bluetoothMessage = "A Bluetooth command is already running"
            return
        }
        bluetoothCommandOutput = ""
        bluetoothCommandProcess.command = ["timeout", "12s", "bluetoothctl"].concat(args)
        bluetoothCommandProcess.running = true
    }

    function setBluetoothPower(enabled) {
        bluetoothPowered = enabled;
        if (!enabled) bluetoothConnected = false
        if (!bluetoothDaemonReady && enabled) {
            startBluetoothService(true)
            return
        }
        runBluetoothCommand(["power", enabled ? "on" : "off"], enabled ? "Turning Bluetooth on…" : "Turning Bluetooth off…");
    }

    function startBluetoothService(powerOnAfterStart) {
        if (bluetoothServiceStartProcess.running) return
        bluetoothPowerAfterServiceStart = powerOnAfterStart === true
        bluetoothMessage = "Requesting Bluetooth service start…"
        bluetoothServiceStartProcess.running = true
    }

    function pairBluetooth(address) {
        if (bluetoothCommandProcess.running) {
            bluetoothMessage = "A Bluetooth command is already running"
            return
        }
        bluetoothConnectAfterPairAddress = String(address || "").trim().toUpperCase()
        runBluetoothCommand(["pair", address], "Pairing with " + address + "…");
    }

    function repairBluetooth(address) {
        if (bluetoothCommandProcess.running) {
            bluetoothMessage = "A Bluetooth command is already running"
            return
        }
        bluetoothRepairAddress = address
        bluetoothConnectAfterPairAddress = String(address || "").trim().toUpperCase()
        runBluetoothCommand(["remove", address], "Removing old pairing before repair…")
    }

    function connectBluetooth(address) {
        lastBluetoothDeviceAddress = String(address || "").trim().toUpperCase()
        bluetoothSettings.lastDeviceAddress = lastBluetoothDeviceAddress
        if (bluetoothSettingsReady) bluetoothSettingsFile.writeAdapter()
        runBluetoothCommand(["connect", address], "Connecting to " + address + "…");
    }

    function disconnectBluetooth(address) {
        runBluetoothCommand(["disconnect", address], "Disconnecting from " + address + "…");
    }

    function trustBluetooth(address) {
        runBluetoothCommand(["trust", address], "Trusting " + address + "…");
    }

    function manageBluetooth() {
        openBluetoothManager();
    }

    function runSystemAction(action) {
        var command = [];
        if (action === "logout") {
            if (activeCompositor === "niri") {
                command = ["niri", "msg", "action", "quit", "--skip-confirmation"];
            } else {
                command = ["hyprctl", "dispatch", "hl.dsp.exit()"];
            }
        } else if (action === "reboot") {
            command = ["systemctl", "reboot"];
        } else if (action === "shutdown") {
            command = ["systemctl", "poweroff"];
        } else {
            console.warn("[SystemActions] Unknown action:", action);
            return;
        }

        closeSwitcher(true);
        Quickshell.execDetached(command);
    }

    property var calendarTimer: Timer {
        interval: 100
        repeat: false
        onTriggered: {
            interval = 100;
            service.calendarPending = false;
            service.calendarOpen = true;
        }
    }

    property var compactClockCalendarTimer: Timer {
        interval: 280
        repeat: false
        onTriggered: {
            service.calendarPending = false;
            service.calendarOpen = true;
        }
    }

    property var clockOpenTimer: Timer {
        interval: 500
        repeat: false
        onTriggered: {
            if (service.compactClockOnMediaPlaying && service.hasPlayingMedia() &&
                    !service.clockOpenAllowedDuringPlayback) {
                service.clockOpenAllowedDuringPlayback = false
                return;
            }
            var wallpaperOpen = service.wallpaperService && service.wallpaperService.selectorOpen;
            if (service.compactClockOpen || service.open || service.appMenuOpen || service.appMenuPending || service.gDictCalcOpen || service.qSysMonOpen ||
                    service.calendarOpen || service.calendarPending || service.idleConfigOpen ||
                    service.wallpaperToggleTimer.running || wallpaperOpen) {
                restart();
                return;
            }
            service.clockCloseRequested = false;
            service.clockSlideCloseRequested = false;
            service.clockOpen = true;
            service.clockOpenAllowedDuringPlayback = false;
        }
    }

    property var compactClockOpenTimer: Timer {
        interval: 100
        repeat: false
        onTriggered: {
            if (!service.compactClockPending) return;
            var wallpaperOpen = service.wallpaperService && service.wallpaperService.selectorOpen;
            if (service.open || service.appMenuOpen || service.appMenuPending || service.qSysMonOpen) {
                service.compactClockPending = false;
                return;
            }
            if (service.calendarOpen || service.calendarPending || service.clockOpen ||
                    service.clockCloseRequested || service.idleConfigOpen || wallpaperOpen ||
                    service.wallpaperToggleTimer.running) {
                restart();
                return;
            }
            service.compactClockPending = false;
            service.compactClockOpen = true;
        }
    }

    function openCalendar() {
        closeSwitcher();
        raiseCardModule("calendar");
        var clockWasVisible = clockOpen || compactClockOpen;
        suspendClocksForCalendar();
        calendarPending = true;
        calendarTimer.interval = clockWasVisible ? 520 : 100;
        calendarTimer.restart();
    }

    function suspendClocksForCalendar() {
        // compactClockOpenTimer.stop();
        // compactClockPending = false;
        // closeCompactClock();
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
    }

    function hasPlayingMedia() {
        var players = Mpris.players.values || []
        for (var i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return true
        }
        return false
    }

    function openCalendarFromCompactClock() {
        suspendClocksForCalendar();
        closeSwitcher();
        raiseCardModule("calendar");
        calendarPending = true;
        if (unreadNotificationCount > 0 && notificationService)
            notificationService.openCenter();
        calendarTimer.stop();
        compactClockCalendarTimer.restart();
    }

    function openClock(allowDuringPlayback) {
        if (!clockCardEnabled) return;
        if (compactClockOnMediaPlaying && hasPlayingMedia() && allowDuringPlayback !== true) return;
        clockOpenAllowedDuringPlayback = allowDuringPlayback === true;
        // compactClockOpenTimer.stop();
        // compactClockPending = false;
        // closeCompactClock(true);
        clockCloseRequested = false;
        clockSlideCloseRequested = false;
        clockOpen = false;
        clockOpenTimer.stop();
        closeSwitcher();
        closeCalendar();
        idleConfigOpen = false;
        wallpaperToggleTimer.stop();
        if (wallpaperService) wallpaperService.closeSelector();
        clockOpenTimer.start();
    }

    function closeClockOnActivity() {
        if (emptyWorkspaceComponentIsPinned("clock")) {
            pendingEmptyWorkspaceClose = "clock";
            return "kept-open";
        }
        closeCompactClock();

        // The idle command that requests the full card can itself produce an
        // immediate resume callback. Let the short transition finish first;
        // once visible, activity closes the full card below.
        if (clockOpenTimer.running) {
            return "opening";
        }

        requestClockClose();
        return "closed";
    }

    function showCompactClock() {
        requestCompactClock();
    }

    function showCompactClockFromEdge() {
        requestCompactClock();
    }

    function requestCompactClock() {
        var wallpaperOpen = wallpaperService && wallpaperService.selectorOpen
        if (calendarOpen || calendarPending || idleConfigOpen || wallpaperOpen || wallpaperToggleTimer.running) {
            compactClockOpenTimer.stop();
            compactClockPending = false;
            return;
        }
        if (!compactClockEnabled) return;
        if (open || appMenuOpen || appMenuPending) {
            compactClockOpenTimer.stop();
            compactClockPending = false;
            return;
        }
        closeSwitcher();
        appMenuTimer.stop();
        appMenuPending = false;
        appMenuOpen = false;
        closeCalendar();
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
        idleConfigOpen = false;
        wallpaperToggleTimer.stop();
        if (wallpaperService) wallpaperService.closeSelector();

        if (compactClockOpen) {
            // Do not reverse an activity or pointer-leave dismissal just
            // because the idle/edge trigger fires again during its animation.
            return;
        } else {
            compactClockPending = true;
            compactClockOpenTimer.restart();
        }
    }

    function closeCompactClock(toCenter) {
        compactClockPointerExitTimer.stop();
        if (compactClockPending) {
            compactClockPending = false;
            compactClockOpenTimer.stop();
        }
        if (!compactClockOpen || compactClockClosing) return;
        compactClockCloseToCenter = toCenter === true;
        compactClockClosing = true;
    }

    function scheduleCompactClockPointerExit(delayMs) {
        compactClockPointerExitTimer.interval = Math.max(1, Number(delayMs) || 240);
        compactClockPointerExitTimer.restart();
    }

    function cancelCompactClockPointerExit() {
        compactClockPointerExitTimer.stop();
    }

    function finishCompactClockClose() {
        compactClockClosing = false;
        compactClockOpen = false;
        compactClockCloseToCenter = false;
    }

    function requestClockClose(force) {
        if (force !== true && emptyWorkspaceComponentIsPinned("clock")) {
            pendingEmptyWorkspaceClose = "clock";
            return false;
        }
        if (!clockOpen) return;
        if (clockShatterAnimationEnabled) {
            clockCloseRequested = true;
        } else if (clockSlideAnimationEnabled) {
            clockSlideCloseRequested = true;
        } else {
            clockCloseRequested = false;
            clockSlideCloseRequested = false;
            clockOpen = false;
        }
    }

    function openIdleConfig() {
        closeSwitcher();
        // compactClockOpenTimer.stop();
        // compactClockPending = false;
        // closeCompactClock();
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
        idleConfigOpen = true;
        idleApplyStatus = "";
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

    function toggleCalendar() {
        if (calendarOpen || calendarPending) {
            closeCalendar();
        } else {
            openCalendar();
        }
    }

    function closeCalendar(force) {
        if (force !== true && emptyWorkspaceComponentIsPinned("calendar")) {
            pendingEmptyWorkspaceClose = "calendar";
            return false;
        }
        calendarTimer.stop();
        calendarPending = false;
        calendarOpen = false;
        return true;
    }

    property var wallpaperToggleTimer: Timer {
        interval: 100
        repeat: false
        onTriggered: {
            if (service.wallpaperService) service.wallpaperService.toggleSelector();
        }
    }

    function toggleWallpaperSelector() {
        closeSwitcher();
        // compactClockOpenTimer.stop();
        // compactClockPending = false;
        // closeCompactClock();
        wallpaperToggleTimer.restart();
    }

    property var appMenuTimer: Timer {
        interval: 100
        repeat: false
        onTriggered: {
            service.appMenuPending = false;
            service.appMenuOpen = true;
        }
    }

    function openAppMenu(initialText) {
        appMenuInitialText = String(initialText || "")
        // cancelCompactClockForAppPanels();
        closeSwitcher(true);
        raiseCardModule("appmenu");
        if (appMenuInitialText.length > 0) {
            appMenuTimer.stop();
            appMenuPending = false;
            appMenuOpen = true;
        } else {
            appMenuPending = true;
            appMenuTimer.restart();
        }
    }

    function toggleAppMenu() {
        if (appMenuOpen || appMenuPending) {
            appMenuTimer.stop();
            appMenuPending = false;
            appMenuOpen = false;
        } else {
            openAppMenu();
        }
    }

    function openGDictCalc(query) {
        // cancelCompactClockForAppPanels();
        closeSwitcher(true);
        raiseCardModule("gdictcalc");
        gDictCalcInitialQuery = String(query || "");
        if (query) gDictCalcSavedExpression = gDictCalcInitialQuery;
        appMenuTimer.stop();
        appMenuPending = false;
        appMenuOpen = false;
        gDictCalcOpen = true;
    }

    function raiseCardModule(moduleName) {
        raisedCardModule = String(moduleName || "")
    }

    function openQSysMon() {
        raiseCardModule("sysmon");
        qSysMonOpen = true;
    }

    function openQNote() {
        raiseCardModule("qnote");
        qNoteOpen = true;
    }

    function closeQNote() {
        qNoteOpen = false;
    }

    function rememberClipboardText(text) {
        var value = String(text || "");
        if (!value.length) return;
        if (clipboardHistory.length && clipboardHistory[0] === value) return;
        var next = clipboardHistory.filter(function(item) { return item !== value; });
        next.unshift(value);
        clipboardHistory = next.slice(0, 50);
    }

    function openClipboardManager() {
        // cancelCompactClockForAppPanels();
        closeSwitcher(true);
        appMenuTimer.stop();
        appMenuPending = false;
        appMenuOpen = false;
        gDictCalcOpen = false;
        qSysMonOpen = false;
        closeCalendar();
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
        idleConfigOpen = false;
        if (wallpaperService) wallpaperService.closeSelector();
        qTextPickerOpen = false;
        clipboardOpen = true;
    }

    function openQTextPicker() {
        // cancelCompactClockForAppPanels();
        closeSwitcher(true);
        appMenuTimer.stop();
        appMenuPending = false;
        appMenuOpen = false;
        gDictCalcOpen = false;
        qSysMonOpen = false;
        qNoteOpen = false;
        clipboardOpen = false;
        closeCalendar(true);
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose(true);
        idleConfigOpen = false;
        if (wallpaperService) wallpaperService.closeSelector();
        raisedCardModule = "qtextpicker";
        qTextPickerOpen = true;
    }

    function captureScreenText() {
        if (qTextPickerCaptureProcess.running) return;
        qTextPickerResult = "";
        qTextPickerStatus = "Select a screen region…";
        qTextPickerCancelRequested = false;
        qTextPickerCapturing = true;
        qTextPickerOpen = false;
        qTextPickerCaptureProcess.running = true;
    }

    function cancelScreenTextCapture() {
        if (!qTextPickerCaptureProcess.running) return;
        qTextPickerCancelRequested = true;
        qTextPickerStatus = "Cancelling selection…";
        qTextPickerCaptureProcess.running = false;
    }

    function copyQTextPickerResult() {
        if (!qTextPickerResult) return;
        Quickshell.clipboardText = qTextPickerResult;
        qTextPickerStatus = "Copied to clipboard.";
    }

    function copyClipboardHistoryItem(text) {
        Quickshell.clipboardText = String(text || "");
        clipboardOpen = false;
    }

    function moveClipboardHistoryItemToNote(text) {
        var value = String(text || "");
        if (!value.length) return;

        pendingClipboardNoteText = value;
        clipboardHistory = clipboardHistory.filter(function(item) { return item !== value; });
        if (clipboardStorageReady) clipboardHistoryFile.writeAdapter();
        clipboardOpen = false;
        openQNote();
    }

    function clearClipboardHistory() {
        clipboardHistory = [];
        if (clipboardStorageReady) clipboardHistoryFile.writeAdapter();
    }

    Component.onCompleted: {
        detectCompositor();
        refresh();
    }
}
