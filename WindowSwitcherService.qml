import QtQuick
import Quickshell
import Quickshell.Io
import "PanelPlacement.js" as PanelPlacement
import Quickshell.Services.Mpris

QtObject {
    id: service

    property var wallpaperService: null
    property var notificationService: null
    property var pendingNotificationSender: null
    property bool open: false
    property bool appSwitcherHovered: false
    property bool appSwitcherTriggerHovered: false
    property bool appSwitcherClosePending: false
    property int volumePercent: 0
    property bool volumeMuted: false
    property bool volumeOsdVisible: false
    property int brightnessPercent: 0
    property bool brightnessOsdVisible: false
    property bool networkOpen: false
    property bool networkConnected: false
    property string networkSummary: ""
    property string networkType: ""
    property bool wifiEnabled: true
    property bool networkScanning: false
    property bool networkBusy: false
    property string networkMessage: ""
    property var networkDevices: []
    property var wifiNetworks: []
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
    property bool forceCardsLeft: false
    property bool spreadCardsMode: false
    property var _cardGetters: ({})
    property var _spreadTargets: ({})
    property real _spreadScreenX: 0
    property real _spreadScreenWidth: 1920
    signal moveCardsRightRequested()
    signal moveCardsLeftRequested()
    onActiveWindowIdChanged: {
        forceCardsRight = false
        forceCardsLeft = false
        spreadCardsMode = false
        _spreadTargets = ({})
    }
    function registerCardPlacement(panelId, getter) {
        _cardGetters[panelId] = getter
        if (spreadCardsMode)
            Qt.callLater(recomputeSpreadTargets)
    }
    function unregisterCardPlacement(panelId) {
        if (_cardGetters[panelId]) {
            delete _cardGetters[panelId]
            if (spreadCardsMode)
                Qt.callLater(recomputeSpreadTargets)
        }
    }
    function moveOpenCardsToRight() {
        forceCardsLeft = false
        spreadCardsMode = false
        _spreadTargets = ({})
        forceCardsRight = true
        moveCardsRightRequested()
    }
    function moveOpenCardsToLeft() {
        forceCardsRight = false
        spreadCardsMode = false
        _spreadTargets = ({})
        forceCardsLeft = true
        moveCardsLeftRequested()
    }
    function recomputeSpreadTargets() {
        if (!spreadCardsMode) return
        var openCards = []
        for (var id in _cardGetters) {
            if (!Object.prototype.hasOwnProperty.call(_cardGetters, id)) continue
            var info = _cardGetters[id]()
            if (info && info.visible && Number(info.width) > 0) {
                openCards.push({
                    id: id,
                    width: Number(info.width),
                    x: Number(info.x || 0)
                })
            }
        }
        if (openCards.length <= 1) {
            spreadCardsMode = false
            _spreadTargets = ({})
            moveCardsRightRequested()
            return
        }
        openCards.sort(function(a, b) {
            if (Math.abs(a.x - b.x) > 1) return a.x - b.x
            return a.id < b.id ? -1 : (a.id > b.id ? 1 : 0)
        })
        _spreadTargets = PanelPlacement.computeSpreadTargets(this, openCards, _spreadScreenX, _spreadScreenWidth, 12, 12)
        moveCardsRightRequested()
    }
    function moveOpenCardsToBestView(screenX, screenWidth) {
        forceCardsRight = false
        forceCardsLeft = false
        _spreadScreenX = Number(screenX || 0)
        _spreadScreenWidth = Number(screenWidth || 1920)
        spreadCardsMode = true
        recomputeSpreadTargets()
    }
    property var sessionService: null
    property bool qSysMonOpen: false
    property bool qBindkeyOpen: false
    property bool qNoteOpen: false
    property bool qGoogleOpen: false
    property string pendingClipboardNoteText: ""
    property alias qNoteNotes: qNoteStore.notes
    property alias qNoteCurrentIndex: qNoteStore.currentIndex
    property alias qNoteLegacyText: qNoteStore.noteText
    property alias qNoteInitialized: qNoteStore.initialized
    property bool qNoteStorageReady: false
    property bool clipboardOpen: false
    property bool qTextPickerOpen: false
    property bool qTextPickerCapturing: false
    property bool colorPickerActive: false
    property string lastPickedColor: ""
    property bool qTextPickerRefining: false
    property bool qTextPickerStacked: false
    property bool qTextPickerCancelRequested: false
    property string qTextPickerResult: ""
    property string qTextPickerImagePath: ""
    property int qTextPickerImageVersion: 0
    property string qTextPickerStatus: "Capture a screen region to save an image or extract text."
    readonly property string qTextPickerDefaultCapturePath: (Quickshell.env("XDG_CACHE_HOME") || ((Quickshell.env("HOME") || "") + "/.cache")) + "/qscrollite/qtextpicker/capture.png"
    property var clipboardHistory: []
    property bool calendarOpen: false
    property bool calendarPending: false
    property bool clockOpen: false
    property bool clockOpenAllowedDuringPlayback: false
    property var clockNow: new Date()
    property bool clockColonVisible: true
    property bool clockCloseRequested: false
    property bool clockSlideCloseRequested: false
    property bool idleConfigOpen: false
    property int idleClockTimeout: 9
    property bool compactClockOnMediaPlaying: false
    property bool clockCardEnabled: true
    property bool useNativeIdleMonitor: false
    property bool externalCompactClockBusy: false
    onClockCardEnabledChanged: {
        if (!clockCardEnabled) {
            clockOpenTimer.stop();
            if (clockOpen) requestClockClose();
        }
    }
    property int idleLockTimeout: 26
    property string idleClockTextColor: "#e2e8f0"
    property string idleDateTextColor: "#94a3b8"
    property string localWeatherLocation: "Jakarta"
    property int idleClockTextSize: 96
    property int clockCardBackgroundOpacity: 100
    property bool clockShatterAnimationEnabled: true
    property bool clockSlideAnimationEnabled: false
    property bool showRssUsage: false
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
    property string emptyWorkspaceAction: "none"
    property int appSwitcherAutoHideTimeout: 2
    onEmptyWorkspaceActionChanged: lastEmptyWorkspaceKey = ""
    property alias pinnedApps: pinnedAppsStore.pinnedApps
    property int columnWidthSmall: 50
    property int columnWidthMedium: 69
    property int columnWidthLarge: 92
    property bool previewOnHover: false
    property var workspaces: []
    property var hoveredWindow: null
    property string activeCompositor: "hyprland"
    property string activeWindowId: ""
    property string activeWorkspaceId: ""
    property int niriEmptyWorkspaceIdx: 1
    property bool activeWorkspaceEmpty: false
    property string lastEmptyWorkspaceKey: ""
    readonly property bool emptyWorkspaceModuleBlocked:
        (emptyWorkspaceAction !== "switcher" && open) ||
        appMenuOpen || appMenuPending ||
        gDictCalcOpen || qSysMonOpen || networkOpen || bluetoothOpen ||
        calendarOpen || calendarPending || calendarTimer.running ||
        clockOpen || clockOpenTimer.running ||
        qNoteOpen || qGoogleOpen || clipboardOpen ||
        qTextPickerOpen || qTextPickerCapturing || colorPickerActive ||
        idleConfigOpen || wallpaperToggleTimer.running ||
        (!!wallpaperService && wallpaperService.selectorOpen) ||
        (!!notificationService && notificationService.notificationCenterOpen)
    onEmptyWorkspaceModuleBlockedChanged: {
        if (!emptyWorkspaceModuleBlocked && activeWorkspaceEmpty && emptyWorkspaceAction !== "none")
            Qt.callLater(refreshEmptyWorkspaceActionSelection);
    }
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

    property var qTextPickerCaptureProcess: Process {
        id: qTextPickerCaptureProcess
        command: [(Quickshell.env("HOME") || "") + "/.config/quickshell/bin/qtextpicker-capture"]
        running: false
        stdout: StdioCollector { id: qTextPickerCaptureOutput }
        stderr: StdioCollector { id: qTextPickerCaptureError }
        onExited: function(exitCode) {
            var wasRefining = service.qTextPickerRefining
            service.qTextPickerCapturing = false
            service.qTextPickerRefining = false
            service.raisedCardModule = "qtextpicker"
            service.qTextPickerOpen = true
            if (service.qTextPickerCancelRequested) {
                service.qTextPickerCancelRequested = false
                service.qTextPickerStatus = "Selection cancelled."
                return
            }
            if (exitCode === 0) {
                if (!wasRefining) {
                    service.qTextPickerImagePath = service.qTextPickerDefaultCapturePath
                    service.qTextPickerImageVersion += 1
                }
                var rawText = String(qTextPickerCaptureOutput.text || "").trim()
                var finalText = wasRefining ? service.cleanOcrText(rawText || service.qTextPickerResult) : rawText
                if (finalText || !wasRefining)
                    service.qTextPickerResult = finalText
                var stderrDetail = String(qTextPickerCaptureError.text || "").trim()
                if (wasRefining) {
                    service.qTextPickerStatus = service.qTextPickerResult
                        ? "Refined OCR text (2x contrast pass + cleanup)."
                        : (stderrDetail || "Refine finished with no text detected.")
                } else {
                    service.qTextPickerStatus = service.qTextPickerResult
                        ? "Captured image and text. Review, refine, or copy."
                        : (stderrDetail ? stderrDetail : "Captured image (no text detected).")
                }
            } else {
                service.qTextPickerStatus = String(qTextPickerCaptureError.text || "").trim()
                    || (exitCode === 130 ? "Selection cancelled." : (wasRefining ? "Refine failed." : "Capture failed."))
            }
        }
    }

    property var qTextPickerImageCopyProcess: Process {
        id: qTextPickerImageCopyProcess
        running: false
        stderr: StdioCollector { id: qTextPickerImageCopyError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                service.qTextPickerStatus = "Image copied to clipboard."
            } else {
                service.qTextPickerStatus = String(qTextPickerImageCopyError.text || "").trim()
                    || "Could not copy image (requires wl-copy)."
            }
        }
    }

    property var qTextPickerImageSaveProcess: Process {
        id: qTextPickerImageSaveProcess
        running: false
        stdout: StdioCollector { id: qTextPickerImageSaveOut }
        stderr: StdioCollector { id: qTextPickerImageSaveError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                var saved = String(qTextPickerImageSaveOut.text || "").trim()
                service.qTextPickerStatus = saved ? ("Saved image to " + saved) : "Image saved to ~/Pictures."
            } else {
                service.qTextPickerStatus = String(qTextPickerImageSaveError.text || "").trim()
                    || "Could not save image."
            }
        }
    }

    property var colorPickerProcess: Process {
        id: colorPickerProcess
        command: [(Quickshell.env("HOME") || "") + "/.config/quickshell/bin/qcolorpicker"]
        running: false
        stdout: StdioCollector { id: colorPickerOutput }
        stderr: StdioCollector { id: colorPickerError }
        onExited: function(exitCode) {
            service.colorPickerActive = false
            if (exitCode === 0) {
                var picked = String(colorPickerOutput.text || "").trim()
                if (picked) {
                    service.lastPickedColor = picked
                    Quickshell.clipboardText = picked
                    if (service.sessionService && service.sessionService.rememberClipboardText)
                        service.sessionService.rememberClipboardText(picked)
                }
            } else if (exitCode !== 130) {
                var err = String(colorPickerError.text || "").trim()
                if (err) console.warn("[QColorPicker]", err)
            }
        }
    }

    function flushQNoteSave() {
        if (qNoteStorageReady) qNoteFile.writeAdapter()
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

    property var iconCache: ({})

    function resolveAppIcon(appId, title) {
        if (!appId) appId = "";
        appId = appId.toString().trim();
        if (iconCache[appId] !== undefined) return iconCache[appId];

        var resolved = "";
        var lower = appId.toLowerCase();

        // The Sakura window class is not itself an installed icon name on
        // this system; the sakura.desktop entry uses terminal-tango.
        if (lower.indexOf("sakura") !== -1) {
            resolved = Quickshell.iconPath("terminal-tango") || "";
        }

        // 1. Try DesktopEntries.heuristicLookup
        if (!resolved) {
            try {
                var entry = DesktopEntries.heuristicLookup(appId);
                if (entry && entry.icon) resolved = Quickshell.iconPath(entry.icon) || "";
            } catch(e) {}
        }

        // 2. Direct icon lookup
        if (!resolved) resolved = Quickshell.iconPath(appId) || Quickshell.iconPath(lower) || "";

        // 3. Known mappings
        if (!resolved) {
            if (lower.indexOf("kitty") !== -1) resolved = Quickshell.iconPath("kitty") || "";
            else if (lower.indexOf("thunar") !== -1) resolved = Quickshell.iconPath("org.xfce.thunar") || Quickshell.iconPath("thunar") || "";
            else if (lower.indexOf("gedit") !== -1) resolved = Quickshell.iconPath("org.gnome.gedit") || Quickshell.iconPath("gedit") || "";
            else if (lower.indexOf("firefox") !== -1) resolved = Quickshell.iconPath("firefox") || "";
            else if (lower.indexOf("code") !== -1) resolved = Quickshell.iconPath("code") || Quickshell.iconPath("visual-studio-code") || "";
        }

        // 4. Fallback
        if (!resolved) resolved = Quickshell.iconPath("application-x-executable") || Quickshell.iconPath("window") || "";
        iconCache[appId] = resolved;
        return resolved;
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

    function publishSortedWorkspaces(wsMap) {
        var wsList = [];
        var keys = Object.keys(wsMap);
        for (var k = 0; k < keys.length; k++) {
            var ws = wsMap[keys[k]];
            if (ws.windows.length === 0) continue; // Exclude empty workspaces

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

        publishSortedWorkspaces(wsMap);
    }

    function parseNiri(windowsJson, workspacesJson) {
        if (!windowsJson) return;
        var windows = JSON.parse(windowsJson);
        var focusedWorkspaceId = "";
        var focusedWorkspaceIdx = "";
        var niriWorkspaces = workspacesJson ? JSON.parse(workspacesJson) : [];
        var niriWorkspaceById = {};
        var maxWsIdx = 0;
        for (var workspaceIndex = 0; workspaceIndex < niriWorkspaces.length; workspaceIndex++) {
            var nws = niriWorkspaces[workspaceIndex];
            if (!nws || nws.id === undefined) continue;
            niriWorkspaceById[String(nws.id)] = nws;
            var nwsIdx = Number(nws.idx !== undefined ? nws.idx : nws.id);
            if (nwsIdx > maxWsIdx) maxWsIdx = nwsIdx;
            if (nws.is_focused) {
                focusedWorkspaceId = String(nws.id);
                focusedWorkspaceIdx = String(nwsIdx);
            }
        }
        service.activeWorkspaceId = focusedWorkspaceIdx || focusedWorkspaceId;
        service.activeWindowId = "";
        var occupiedByRawId = {};
        var focusedWorkspaceWindowCount = 0;
        for (var windowIndex = 0; windowIndex < windows.length; windowIndex++) {
            var rawWsId = String(windows[windowIndex].workspace_id);
            occupiedByRawId[rawWsId] = true;
            if (rawWsId === focusedWorkspaceId)
                focusedWorkspaceWindowCount++;
        }
        var emptyIdx = maxWsIdx + 1;
        for (var ei = 0; ei < niriWorkspaces.length; ei++) {
            var ews = niriWorkspaces[ei];
            if (!ews || ews.id === undefined || occupiedByRawId[String(ews.id)]) continue;
            var candidateIdx = Number(ews.idx !== undefined ? ews.idx : ews.id);
            if (candidateIdx > 0 && candidateIdx < emptyIdx)
                emptyIdx = candidateIdx;
        }
        service.niriEmptyWorkspaceIdx = Math.max(1, emptyIdx);
        if (focusedWorkspaceId)
            updateEmptyWorkspaceAction(focusedWorkspaceWindowCount === 0);

        var wsMap = {};

        for (var i = 0; i < windows.length; i++) {
            var w = windows[i];
            var rawId = w.workspace_id !== undefined ? String(w.workspace_id) : "1";
            var wsMeta = niriWorkspaceById[rawId];
            var wsId = (wsMeta && wsMeta.idx !== undefined) ? Number(wsMeta.idx) : (Number(rawId) || 1);
            var wsName = (wsMeta && wsMeta.name) ? String(wsMeta.name) : wsId.toString();
            if (!wsMap[wsId]) {
                wsMap[wsId] = {
                    id: wsId,
                    name: wsName,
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
                workspaceName: wsName,
                floating: !!w.is_floating,
                x: colIdx,
                y: rowIdx,
                width: (w.layout && w.layout.window_size) ? w.layout.window_size[0] : 0,
                height: (w.layout && w.layout.window_size) ? w.layout.window_size[1] : 0,
                focused: !!w.is_focused
            });
        }

        publishSortedWorkspaces(wsMap);
    }

    function refresh() {
        if (isRefreshing) {
            refreshPending = true;
            return;
        }
        isRefreshing = true;
        fetchProc.running = true;
    }

    property var hyprlandDebounceTimer: Timer {
        interval: 35
        repeat: false
        onTriggered: service.refresh()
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
            hyprlandDebounceTimer.restart();
    }

    function updateEmptyWorkspaceAction(isEmpty) {
        if (!activeWorkspaceId) return;
        if (!isEmpty) {
            var wasEmpty = activeWorkspaceEmpty;
            activeWorkspaceEmpty = false;
            lastEmptyWorkspaceKey = "";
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

        if (emptyWorkspaceModuleBlocked)
            return;

        lastEmptyWorkspaceKey = key;

        if (emptyWorkspaceAction === "clock")
            openClock(true);
        else if (emptyWorkspaceAction === "switcher")
            openSwitcher(true);
        else if (emptyWorkspaceAction === "calendar")
            openCalendar();
    }

    function emptyWorkspaceComponentIsPinned(component) {
        return activeWorkspaceEmpty && emptyWorkspaceAction === component;
    }

    function selectEmptyWorkspaceAction(action) {
        var previous = emptyWorkspaceAction;
        emptyWorkspaceAction = String(action || "none");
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
        interval: service.open ? 500 : 5000
        repeat: true
        running: (service.open || service.clockOpen || service.emptyWorkspaceAction !== "none") &&
            (service.activeCompositor === "niri" || !hyprlandEventSocket.connected)
        onTriggered: {
            service.refresh();
        }
    }

    // All visible clock surfaces share one-second time updates and separator blink.
    property var clockTimer: Timer {
        interval: 1000
        repeat: true
        running: service.open || service.clockOpen || service.calendarOpen
        onTriggered: {
            service.clockNow = new Date()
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

    function splitNmcliFields(line) {
        var fields = [];
        var current = "";
        for (var i = 0; i < line.length; i++) {
            var ch = line.charAt(i);
            if (ch === "\\" && i + 1 < line.length && (line.charAt(i + 1) === ":" || line.charAt(i + 1) === "\\")) {
                current += line.charAt(i + 1);
                i++;
            } else if (ch === ":") {
                fields.push(current);
                current = "";
            } else {
                current += ch;
            }
        }
        fields.push(current);
        return fields;
    }

    function parseNetworkDeviceLines(rawText) {
        var lines = String(rawText || "").trim().split("\n");
        var connected = false;
        var summary = "";
        var netType = "";
        var devices = [];
        for (var i = 0; i < lines.length; i++) {
            if (!lines[i]) continue;
            var fields = splitNmcliFields(lines[i]);
            if (fields.length < 3) continue;
            var dev = fields[0];
            var type = fields[1].toLowerCase();
            var state = fields[2].toLowerCase();
            var conn = fields.slice(3).join(":");
            if (type === "wifi" || type === "ethernet") {
                devices.push({
                    device: dev,
                    type: type,
                    state: state,
                    connection: conn && conn !== "--" ? conn : ""
                });
                if (state.indexOf("connected") === 0 && !connected) {
                    connected = true;
                    netType = type;
                    summary = (conn && conn !== "--") ? conn : dev;
                }
            }
        }
        return {
            connected: connected,
            summary: summary,
            type: netType,
            devices: devices
        };
    }

    property var networkReadProcess: Process {
        id: networkReadProcess
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var parsed = service.parseNetworkDeviceLines(text)
                service.networkConnected = parsed.connected
                service.networkSummary = parsed.summary
                service.networkType = parsed.type
            }
        }
    }

    property var networkDetailProcess: Process {
        id: networkDetailProcess
        command: ["bash", "-c", "printf '__QS_RADIO__\\n'; nmcli radio wifi 2>&1; printf '\\n__QS_DEVICES__\\n'; nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device status 2>&1; printf '\\n__QS_SAVED__\\n'; nmcli -t -f NAME,TYPE connection show 2>&1; printf '\\n__QS_WIFI__\\n'; nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan no 2>&1"]
        running: false
        stdout: StdioCollector {
            onTextChanged: {
                var output = String(text || "")
                var radioIdx = output.indexOf("__QS_RADIO__")
                var devIdx = output.indexOf("__QS_DEVICES__")
                var savedIdx = output.indexOf("__QS_SAVED__")
                var wifiIdx = output.indexOf("__QS_WIFI__")

                if (radioIdx >= 0 && devIdx > radioIdx) {
                    var radioRaw = output.slice(radioIdx + 12, devIdx).trim().toLowerCase()
                    service.wifiEnabled = radioRaw.indexOf("enabled") >= 0
                }

                if (devIdx >= 0 && savedIdx > devIdx) {
                    var devParsed = service.parseNetworkDeviceLines(output.slice(devIdx + 14, savedIdx))
                    service.networkConnected = devParsed.connected
                    service.networkSummary = devParsed.summary
                    service.networkType = devParsed.type
                    service.networkDevices = devParsed.devices
                }

                var savedWifi = {}
                if (savedIdx >= 0 && wifiIdx > savedIdx) {
                    var savedLines = output.slice(savedIdx + 12, wifiIdx).trim().split("\n")
                    for (var s = 0; s < savedLines.length; s++) {
                        if (!savedLines[s]) continue
                        var sf = service.splitNmcliFields(savedLines[s])
                        if (sf.length >= 2 && sf[1].indexOf("wireless") >= 0) {
                            savedWifi[sf[0]] = true
                        }
                    }
                }

                if (wifiIdx >= 0) {
                    var wifiLines = output.slice(wifiIdx + 11).trim().split("\n")
                    var bySsid = {}
                    for (var w = 0; w < wifiLines.length; w++) {
                        if (!wifiLines[w]) continue
                        var wf = service.splitNmcliFields(wifiLines[w])
                        if (wf.length < 4) continue
                        var inUse = wf[0].trim() === "*"
                        var ssid = wf[1].trim()
                        if (!ssid) continue
                        var signal = parseInt(wf[2], 10)
                        if (isNaN(signal)) signal = 0
                        var security = wf.slice(3).join(":").trim()
                        var existing = bySsid[ssid]
                        if (!existing || inUse || (!existing.inUse && signal > existing.signal)) {
                            bySsid[ssid] = {
                                ssid: ssid,
                                signal: signal,
                                security: security && security !== "--" ? security : "Open",
                                secured: !!(security && security !== "--"),
                                inUse: inUse || (existing ? existing.inUse : false),
                                saved: !!savedWifi[ssid]
                            }
                        }
                    }
                    var list = Object.keys(bySsid).map(function(k) { return bySsid[k] })
                    list.sort(function(a, b) {
                        if (a.inUse !== b.inUse) return a.inUse ? -1 : 1
                        if (a.saved !== b.saved) return a.saved ? -1 : 1
                        if (a.signal !== b.signal) return b.signal - a.signal
                        return a.ssid.localeCompare(b.ssid)
                    })
                    service.wifiNetworks = list
                }
            }
        }
    }

    property var networkDetailRefreshTimer: Timer {
        interval: 4000
        repeat: true
        running: service.networkOpen
        onTriggered: service.refreshNetworkDetails()
    }

    property var networkScanProcess: Process {
        id: networkScanProcess
        command: ["nmcli", "device", "wifi", "rescan"]
        running: false
        stdout: StdioCollector { onTextChanged: {} }
        stderr: StdioCollector { onTextChanged: {} }
        onExited: function(exitCode) {
            service.networkScanning = false
            if (exitCode !== 0 && !service.networkMessage)
                service.networkMessage = "Wi-Fi scan completed with warnings"
            service.refreshNetworkDetails()
        }
    }

    property var networkCommandProcess: Process {
        id: networkCommandProcess
        running: false
        property string pendingSuccessMessage: ""
        property string collectedError: ""
        stdout: StdioCollector { onTextChanged: {} }
        stderr: StdioCollector {
            onTextChanged: {
                var err = String(text || "").trim()
                if (err) service.networkCommandProcess.collectedError = err
            }
        }
        onExited: function(exitCode) {
            service.networkBusy = false
            if (exitCode === 0) {
                service.networkMessage = pendingSuccessMessage
            } else {
                service.networkMessage = collectedError || "Network command failed"
            }
            collectedError = ""
            pendingSuccessMessage = ""
            service.refreshNetworkDetails()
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

    function openSwitcher(skipRefresh) {
        appSwitcherHovered = false;
        appSwitcherClosePending = false;
        if (skipRefresh !== true) {
            detectCompositor();
            workspaces = [];
            activeWindowId = "";
            refresh();
        }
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
        if (networkOpen) {
            refreshNetworkDetails()
            return
        }
        if (!networkReadProcess.running) networkReadProcess.running = true
    }

    function openNetworkManager() {
        networkOpen = true;
        networkMessage = "";
        refreshNetworkDetails();
        if (wifiEnabled) scanWifi();
    }

    function closeNetworkManager() {
        networkOpen = false;
    }

    function refreshNetworkDetails() {
        if (!networkDetailProcess.running) networkDetailProcess.running = true;
    }

    function runNetworkCommand(args, busyMessage, successMessage) {
        if (networkCommandProcess.running) {
            networkMessage = "A network operation is already in progress";
            return false;
        }
        networkBusy = true;
        networkMessage = busyMessage || "";
        networkCommandProcess.collectedError = "";
        networkCommandProcess.pendingSuccessMessage = successMessage || "";
        networkCommandProcess.command = ["nmcli"].concat(args);
        networkCommandProcess.running = true;
        return true;
    }

    function setWifiEnabled(enabled) {
        runNetworkCommand(
            ["radio", "wifi", enabled ? "on" : "off"],
            enabled ? "Enabling Wi-Fi…" : "Disabling Wi-Fi…",
            enabled ? "Wi-Fi enabled" : "Wi-Fi disabled"
        );
    }

    function toggleWifi() {
        setWifiEnabled(!wifiEnabled);
    }

    function scanWifi() {
        if (!wifiEnabled || networkScanProcess.running) return;
        networkScanning = true;
        networkScanProcess.running = true;
    }

    function connectWifi(ssid, password) {
        if (!ssid) return;
        var args = ["device", "wifi", "connect", ssid];
        if (password && password.length > 0) {
            args.push("password");
            args.push(password);
        }
        runNetworkCommand(args, "Connecting to " + ssid + "…", "Connected to " + ssid);
    }

    function disconnectDevice(device) {
        if (!device) return;
        runNetworkCommand(["device", "disconnect", device], "Disconnecting " + device + "…", "Disconnected " + device);
    }

    function connectDevice(device) {
        if (!device) return;
        runNetworkCommand(["device", "connect", device], "Connecting " + device + "…", "Connected " + device);
    }

    function forgetWifi(ssid) {
        if (!ssid) return;
        runNetworkCommand(["connection", "delete", "id", ssid], "Forgetting " + ssid + "…", "Forgot " + ssid);
    }

    function closeSwitcher(force, allowPinnedClose) {
        if (allowPinnedClose !== true && emptyWorkspaceComponentIsPinned("switcher")) {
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

    property var _appEntryCache: ({})

    function appEntryForWindow(win) {
        if (!win) return null;
        var key = String(win.appId || win.title || "");
        if (!key) return null;
        if (key in _appEntryCache) return _appEntryCache[key];
        var entry = null;
        try { entry = DesktopEntries.heuristicLookup(key); } catch (e) {}
        _appEntryCache[key] = entry;
        return entry;
    }

    function normalizedDesktopEntryId(id) {
        var value = String(id || "").trim();
        if (value && !value.endsWith(".desktop")) value += ".desktop";
        return value;
    }

    function windowDesktopEntryId(win) {
        var entry = appEntryForWindow(win);
        return (entry && entry.id) ? normalizedDesktopEntryId(entry.id) : "";
    }

    function pinnedAppIsRunning(id) {
        var targetId = normalizedDesktopEntryId(id).toLowerCase();
        if (!targetId) return false;
        for (var i = 0; i < workspaces.length; i++) {
            var windows = workspaces[i].windows || [];
            for (var j = 0; j < windows.length; j++) {
                if (windowDesktopEntryId(windows[j]).toLowerCase() === targetId) return true;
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
        var appId = windowDesktopEntryId(win);
        return appId !== "" && pinnedApps.indexOf(appId) >= 0;
    }

    function toggleWindowAppPinned(win) {
        var appId = windowDesktopEntryId(win);
        if (!appId) return;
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

    function focusWorkspace(workspaceId) {
        if (workspaceId === undefined || workspaceId === null) return;
        if (activeCompositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(workspaceId)]);
        } else {
            var num = Number(workspaceId);
            var target = !isNaN(num) ? String(num) : JSON.stringify(String(workspaceId));
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + target + " })"]);
        }
    }

    function nextWorkspace() {
        if (activeCompositor === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-down"]);
        } else {
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = \"+1\" })"]);
        }
        closeSwitcher(true);
    }

    function nextEmptyWorkspace() {
        if (activeCompositor === "niri") {
            focusWorkspace(niriEmptyWorkspaceIdx);
            closeSwitcher(true);
            return;
        }
        var used = {};
        for (var i = 0; i < workspaces.length; i++) {
            var wsId = workspaces[i] && workspaces[i].id !== undefined ? String(workspaces[i].id) : "";
            if (wsId.length > 0)
                used[wsId] = true;
        }
        var currentNum = parseInt(activeWorkspaceId, 10);
        var candidate = Math.max(1, (isNaN(currentNum) ? 0 : currentNum) + 1);
        while (used[String(candidate)])
            candidate++;
        focusWorkspace(candidate);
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
        if (bluetoothCommandProcess.running) {
            bluetoothMessage = "A Bluetooth command is already running"
            return false
        }
        bluetoothMessage = message || ""
        bluetoothCommandOutput = ""
        bluetoothCommandProcess.command = ["timeout", "12s", "bluetoothctl"].concat(args)
        bluetoothCommandProcess.running = true
        return true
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
        if (!runBluetoothCommand(["pair", address], "Pairing with " + address + "…")) return
        bluetoothConnectAfterPairAddress = String(address || "").trim().toUpperCase()
    }

    function repairBluetooth(address) {
        if (!runBluetoothCommand(["remove", address], "Removing old pairing before repair…")) return
        bluetoothRepairAddress = address
        bluetoothConnectAfterPairAddress = String(address || "").trim().toUpperCase()
    }

    function connectBluetooth(address) {
        lastBluetoothDeviceAddress = String(address || "").trim().toUpperCase()
        bluetoothSettings.lastDeviceAddress = lastBluetoothDeviceAddress
        runBluetoothCommand(["connect", address], "Connecting to " + address + "…");
    }

    function disconnectBluetooth(address) {
        runBluetoothCommand(["disconnect", address], "Disconnecting from " + address + "…");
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
            if (service.externalCompactClockBusy || service.open || service.appMenuOpen || service.appMenuPending || service.gDictCalcOpen || service.qSysMonOpen ||
                    service.qNoteOpen || service.qGoogleOpen || service.clipboardOpen || service.qTextPickerOpen || service.qTextPickerCapturing ||
                    service.networkOpen || service.bluetoothOpen || service.calendarOpen || service.calendarPending || service.idleConfigOpen ||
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

    function openCalendar() {
        closeSwitcher();
        raiseCardModule("calendar");
        var clockWasVisible = clockOpen || externalCompactClockBusy;
        suspendClocksForCalendar();
        calendarPending = true;
        calendarTimer.interval = clockWasVisible ? 520 : 100;
        calendarTimer.restart();
    }

    function suspendClocksForCalendar() {
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
    }

    function hasPlayingMedia() {
        if (sessionService) return sessionService.hasPlayingMedia()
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
        calendarTimer.interval = 280;
        calendarTimer.restart();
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
            return "kept-open";
        }

        // The idle command that requests the full card can itself produce an
        // immediate resume callback. Let the short transition finish first;
        // once visible, activity closes the full card below.
        if (clockOpenTimer.running) {
            return "opening";
        }

        requestClockClose();
        return "closed";
    }

    function requestClockClose(force) {
        if (force !== true && emptyWorkspaceComponentIsPinned("clock")) {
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
        closeSwitcher(true);
        raiseCardModule("gdictcalc");
        var initialQuery = String(query || "");
        if (initialQuery && sessionService) sessionService.gDictCalcSavedExpression = initialQuery;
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

    function openQBindkey() {
        raiseCardModule("qbindkey");
        qBindkeyOpen = true;
    }

    function closeQBindkey() {
        qBindkeyOpen = false;
    }

    function openQNote() {
        raiseCardModule("qnote");
        qNoteOpen = true;
    }

    function closeQNote() {
        qNoteOpen = false;
    }

    function openQGoogle() {
        raiseCardModule("qgoogle");
        qGoogleOpen = true;
    }

    function closeQGoogle() {
        qGoogleOpen = false;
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
        closeCalendar();
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
        idleConfigOpen = false;
        if (wallpaperService) wallpaperService.closeSelector();
        raisedCardModule = "qtextpicker";
        qTextPickerOpen = true;
    }

    function cleanOcrText(text) {
        var value = String(text || "");
        if (!value) return "";
        value = value.replace(/\r\n/g, "\n").replace(/\r/g, "\n");
        // Join words split by end-of-line hyphenation
        value = value.replace(/([A-Za-z0-9])-\n([A-Za-z0-9])/g, "$1$2");
        // Trim trailing whitespace per line and collapse excessive blank lines
        var lines = value.split("\n").map(function(line) {
            return line.replace(/[ \t]+$/g, "");
        });
        value = lines.join("\n").replace(/\n{3,}/g, "\n\n").trim();
        return value;
    }

    function captureScreenText() {
        if (qTextPickerCaptureProcess.running) return;
        qTextPickerResult = "";
        qTextPickerStatus = "Select a screen region to capture…";
        qTextPickerCancelRequested = false;
        qTextPickerRefining = false;
        qTextPickerCapturing = true;
        qTextPickerOpen = false;
        qTextPickerCaptureProcess.command = [
            (Quickshell.env("HOME") || "") + "/.config/quickshell/bin/qtextpicker-capture",
            "--out", qTextPickerDefaultCapturePath
        ];
        qTextPickerCaptureProcess.running = true;
    }

    function refineQTextPicker() {
        if (qTextPickerCaptureProcess.running) return;
        if (qTextPickerImagePath !== "") {
            qTextPickerRefining = true;
            qTextPickerCancelRequested = false;
            qTextPickerStatus = "Refining OCR (2x contrast pass + cleanup)…";
            qTextPickerCaptureProcess.command = [
                (Quickshell.env("HOME") || "") + "/.config/quickshell/bin/qtextpicker-capture",
                "--ocr-only", qTextPickerImagePath,
                "--refine"
            ];
            qTextPickerCaptureProcess.running = true;
            return;
        }
        if (!qTextPickerResult) return;
        qTextPickerResult = cleanOcrText(qTextPickerResult);
        qTextPickerStatus = "Refined text formatting.";
    }

    function copyQTextPickerImage() {
        if (!qTextPickerImagePath || qTextPickerImageCopyProcess.running) return;
        qTextPickerImageCopyProcess.command = [
            "bash", "-c",
            "wl-copy --type image/png < \"$1\"",
            "_", qTextPickerImagePath
        ];
        qTextPickerImageCopyProcess.running = true;
    }

    function saveQTextPickerImage() {
        if (!qTextPickerImagePath || qTextPickerImageSaveProcess.running) return;
        qTextPickerStatus = "Saving image…";
        qTextPickerImageSaveProcess.command = [
            "bash", "-c",
            "test -s \"$1\" || { printf 'Captured image is no longer available.\\n' >&2; exit 1; }; " +
            "dest_dir=\"${XDG_PICTURES_DIR:-$HOME/Pictures}\"; mkdir -p \"$dest_dir\"; " +
            "dest=\"$dest_dir/ScreenCapture-$(date +%Y%m%d-%H%M%S-%N).png\"; " +
            "cp -- \"$1\" \"$dest\" && printf '%s\\n' \"$dest\"",
            "_", qTextPickerImagePath
        ];
        qTextPickerImageSaveProcess.running = true;
    }

    function clearQTextPickerCapture() {
        if (qTextPickerCaptureProcess.running) return;
        qTextPickerImagePath = "";
        qTextPickerResult = "";
        qTextPickerStatus = "Cleared. Select a screen region to capture.";
    }

    function pickScreenColor() {
        if (colorPickerProcess.running) return;
        closeSwitcher(true);
        appMenuTimer.stop();
        appMenuPending = false;
        appMenuOpen = false;
        clipboardOpen = false;
        clockOpenTimer.stop();
        if (clockOpen) requestClockClose();
        if (wallpaperService) wallpaperService.closeSelector();
        colorPickerActive = true;
        colorPickerProcess.running = true;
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

    function copyClipboardHistoryItem(item) {
        var raw = String(item || "");
        if (sessionService && sessionService.isClipboardImageItem(item)) {
            sessionService.copyClipboardImage(item);
        } else {
            Quickshell.clipboardText = raw;
        }
        clipboardOpen = false;
    }

    function removeClipboardHistoryItem(item) {
        if (sessionService) sessionService.removeClipboardHistoryItem(item);
    }

    function moveClipboardHistoryItemToNote(item) {
        if (sessionService && sessionService.isClipboardImageItem(item)) return;
        var value = String(item || "");
        if (!value.length) return;

        pendingClipboardNoteText = value;
        if (sessionService) sessionService.removeClipboardHistoryItem(value);
        clipboardOpen = false;
        openQNote();
    }

    Component.onCompleted: {
        detectCompositor();
        refresh();
    }
}
