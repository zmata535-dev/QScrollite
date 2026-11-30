import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import "."

ShellRoot {
    id: root

    property var wallpaperService: service
    property bool switcherIntroActive: true

    function ensureHypridleForQuickShellIdleCallbacks() {
        if (switcherService.useNativeIdleMonitor) return;
        var signature = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE");
        var desktop = (Quickshell.env("XDG_CURRENT_DESKTOP") || "").toString().toLowerCase();
        if ((!signature || signature === "") && desktop.indexOf("hyprland") === -1) return;
        Quickshell.execDetached(["bash", "-c", "pgrep -x hypridle >/dev/null || exec hypridle"]);
    }

    Component.onCompleted: ensureHypridleForQuickShellIdleCallbacks()

    function closeAllShellPanels() {
        wallpaperService.closeSelector()
        notifications.closeCenter()
        switcherService.closeSwitcher(true, true)
        switcherService.closeBluetoothManager()
        switcherService.appMenuTimer.stop()
        switcherService.appMenuPending = false
        switcherService.appMenuOpen = false
        switcherService.gDictCalcOpen = false
        switcherService.qSysMonOpen = false
        switcherService.qNoteOpen = false
        switcherService.clipboardOpen = false
        switcherService.qTextPickerOpen = false
        switcherService.closeCalendar(true)
        switcherService.clockOpenTimer.stop()
        switcherService.requestClockClose(true)
        switcherService.closeCompactClock()
        switcherService.idleConfigOpen = false
        switcherService.forceCardsRight = false
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.wallpaperService.selectorOpen || notifications.notificationCenterOpen ||
            switcherService.open || switcherService.bluetoothOpen || switcherService.appMenuOpen ||
            switcherService.appMenuPending || switcherService.gDictCalcOpen || switcherService.qSysMonOpen ||
            switcherService.qNoteOpen || switcherService.clipboardOpen || switcherService.qTextPickerOpen || switcherService.calendarOpen ||
            switcherService.calendarPending || switcherService.clockOpen || switcherService.compactClockOpen ||
            switcherService.compactClockPending || switcherService.idleConfigOpen
        onActivated: {
            if (notifications.notificationCenterOpen) {
                notifications.closeCenter()
                return
            }
            if (switcherService.calendarOpen || switcherService.calendarPending) {
                switcherService.closeCalendar(true)
                return
            }
            root.closeAllShellPanels()
        }
    }

    WallpaperService {
        id: service
    }

    Variants {
        model: Quickshell.screens
        BackgroundLayer {
            service: root.wallpaperService
        }
    }

    LazyLoader {
        active: root.wallpaperService.selectorOpen

        WallpaperSelector {
            service: root.wallpaperService
            windowSwitcherService: switcherService
        }
    }

    LazyLoader {
        id: polkitAgentLoader
        active: !switcherService.compactClockOpen

        PolkitAgent {
            onIsRegisteredChanged: console.log("[PolkitAgent] Registered:", isRegistered)
            onAuthenticationRequestStarted: console.log("[PolkitAgent] Request started. Action:", flow ? flow.actionId : "")
        }
    }

    LazyLoader {
        active: polkitAgentLoader.item !== null && polkitAgentLoader.item.isActive && polkitAgentLoader.item.flow !== null

        PolkitDialog {
            agent: polkitAgentLoader.item
        }
    }

    WindowSwitcherService {
        id: switcherService
        wallpaperService: root.wallpaperService
        notificationService: notifications
    }

    NotificationService {
        id: notifications
        switcherService: switcherService
    }

    Connections {
        target: Quickshell
        Component.onCompleted: switcherService.rememberClipboardText(Quickshell.clipboardText)
        function onClipboardTextChanged() {
            switcherService.rememberClipboardText(Quickshell.clipboardText)
        }
    }

    LazyLoader {
        active: notifications.toasts.length > 0

        NotificationPopups {
            service: notifications
        }
    }

    LazyLoader {
        active: notifications.notificationCenterOpen

        NotificationCenter {
            service: notifications
        }
    }

    LazyLoader {
        active: switcherService.open

        AppSwitcher {
            service: switcherService
        }
    }

    LazyLoader {
        active: root.switcherIntroActive

        AppSwitcherIntro {
            onHandoff: switcherService.openSwitcher()
            onFinished: root.switcherIntroActive = false
        }
    }

    LazyLoader {
        active: switcherService.volumeOsdVisible

        VolumeOSD {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.brightnessOsdVisible

        BrightnessOSD {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.bluetoothOpen

        BluetoothManager {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.appMenuOpen

        AppMenu {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.gDictCalcOpen

        GDictCalc {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.qSysMonOpen

        QSysMon {
            service: switcherService
        }
    }

    LazyLoader {
        // Wait for qnote.json to load before QNote snapshots the notes array.
        active: switcherService.qNoteOpen && switcherService.qNoteStorageReady

        QNote {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.clipboardOpen

        ClipboardManager {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.qTextPickerOpen

        QTextPicker {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.qTextPickerCapturing

        QTextPickerCaptureCancel {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.calendarOpen

        Calendar {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.clockOpen

        ClockCard {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.compactClockOpen

        CompactClock {
            service: switcherService
        }
    }

    LazyLoader {
        active: switcherService.idleConfigOpen

        QSetting {
            service: switcherService
        }
    }

    HotCornerService {
        id: hotCornerService
        switcherService: switcherService
        enabled: !switcherService.compactClockOpen
    }

    Variants {
        model: Quickshell.screens
        CompactClockEdge {
            service: switcherService
        }
    }

    Variants {
        model: Quickshell.screens
        HotEdgeLeft {
            onCloseShellCardsRequested: root.closeAllShellPanels()
        }
    }

    Variants {
        model: Quickshell.screens
        HotEdgeRight {
            onMoveCardsRightRequested: switcherService.moveOpenCardsToRight()
        }
    }

    Variants {
        model: Quickshell.screens
        AppSwitcherEdge {
            service: switcherService
        }
    }

    LazyLoader {
        active: !switcherService.compactClockOpen

        Item {
            Variants {
                model: Quickshell.screens
                HotCornerBottomRight {
                    service: hotCornerService
                }
            }

            Variants {
                model: Quickshell.screens
                HotCornerBottomLeft {
                    service: hotCornerService
                }
            }

            Variants {
                model: Quickshell.screens
                HotCornerTopRight {
                    service: hotCornerService
                }
            }

            Variants {
                model: Quickshell.screens
                HotCornerTopLeft {
                    service: hotCornerService
                }
            }
        }
    }

    IpcHandler {
        target: "notifications"

        function status(): string {
            return JSON.stringify({
                unread: notifications.unreadCount,
                visible: notifications.toasts.length,
                doNotDisturb: notifications.doNotDisturb,
                timeoutSeconds: notifications.timeoutSeconds
            }, null, 2);
        }

        function toggleDnd(): string {
            notifications.toggleDnd();
            return notifications.doNotDisturb ? "Do Not Disturb on" : "Do Not Disturb off";
        }

        function toggleCenter(): string {
            if (notifications.notificationCenterOpen)
                notifications.closeCenter();
            else
                notifications.openCenter();
            return notifications.notificationCenterOpen ? "open" : "closed";
        }
    }

    IpcHandler {
        target: "hotcorner"

        function status(): string {
            return JSON.stringify({
                enabled: hotCornerService.enabled,
                activeCompositor: hotCornerService.activeCompositor,
                explicitCompositor: hotCornerService.explicitCompositor,
                detectedCompositor: hotCornerService.detectedCompositor,
                cornerSize: hotCornerService.cornerSize,
                cooldownMs: hotCornerService.cooldownMs,
                visualFeedback: hotCornerService.visualFeedback,
                corners: {
                    bottom_right: "switch focus right",
                    bottom_left: "switch focus left",
                    top_right: "center focused",
                    top_left: "toggle QNote"
                }
            }, null, 2);
        }

        function toggle(): string {
            hotCornerService.enabled = !hotCornerService.enabled;
            return hotCornerService.enabled ? "enabled" : "disabled";
        }

        function enable(): void {
            hotCornerService.enabled = true;
        }

        function disable(): void {
            hotCornerService.enabled = false;
        }

        function setCompositor(comp: string): string {
            if (comp === "niri" || comp === "hyprland") {
                hotCornerService.explicitCompositor = comp;
            } else if (comp === "auto" || comp === "reset") {
                hotCornerService.explicitCompositor = "";
                hotCornerService.detectCompositor();
            }
            return hotCornerService.activeCompositor;
        }

        function testIcon(name: string): string {
            var p = Quickshell.iconPath(name);
            var entry = DesktopEntries.heuristicLookup(name);
            var entryIcon = entry ? entry.icon : "";
            var entryPath = entryIcon ? Quickshell.iconPath(entryIcon) : "";
            return JSON.stringify({ name: name, path: p, entryName: entry ? entry.name : "", entryIcon: entryIcon, entryPath: entryPath });
        }

        function trigger(corner: string): string {
            var ok = hotCornerService.triggerCorner(corner, "");
            return ok ? "triggered " + corner : "ignored (cooldown or disabled)";
        }

        function setSize(px: string): void {
            var s = parseInt(px);
            if (s > 0) hotCornerService.cornerSize = s;
        }

        function setCooldown(ms: string): void {
            var c = parseInt(ms);
            if (c >= 0) hotCornerService.cooldownMs = c;
        }
    }

    IpcHandler {
        target: "switcher"

        function status(): string {
            return JSON.stringify({
                open: switcherService.open,
                previewOnHover: switcherService.previewOnHover,
                activeCompositor: switcherService.activeCompositor,
                activeWindowId: switcherService.activeWindowId,
                workspacesCount: switcherService.workspaces.length,
                workspaces: switcherService.workspaces
            }, null, 2);
        }

        function toggle(): string {
            switcherService.toggle();
            return switcherService.open ? "open" : "closed";
        }

        function open(): void {
            switcherService.openSwitcher();
        }

        function close(): void {
            switcherService.closeSwitcher();
        }

        function togglePreview(): string {
            switcherService.previewOnHover = !switcherService.previewOnHover;
            return switcherService.previewOnHover ? "on" : "off";
        }

        function refresh(): void {
            switcherService.refresh();
        }

        function intro(): void {
            root.switcherIntroActive = true;
        }

    }

    IpcHandler {
        target: "appmenu"

        function toggle(): string {
            switcherService.toggleAppMenu();
            return switcherService.appMenuPending ? "opening" : (switcherService.appMenuOpen ? "open" : "closed");
        }

        function open(): void {
            switcherService.openAppMenu();
        }

        function close(): void {
            switcherService.appMenuTimer.stop();
            switcherService.appMenuPending = false;
            switcherService.appMenuOpen = false;
        }
    }

    IpcHandler {
        target: "gdictcalc"

        function open(): void {
            switcherService.openGDictCalc("");
        }

        function close(): void {
            switcherService.gDictCalcOpen = false;
        }

        function toggle(): string {
            if (switcherService.gDictCalcOpen) {
                switcherService.gDictCalcOpen = false;
            } else {
                switcherService.openGDictCalc("");
            }
            return switcherService.gDictCalcOpen ? "open" : "closed";
        }
    }

    IpcHandler {
        target: "qsysmon"

        function open(): void {
            switcherService.openQSysMon();
        }

        function close(): void {
            switcherService.qSysMonOpen = false;
        }
    }

    IpcHandler {
        target: "qnote"

        function open(): void {
            switcherService.openQNote();
        }

        function toggle(): string {
            if (switcherService.qNoteOpen)
                switcherService.closeQNote();
            else
                switcherService.openQNote();
            return switcherService.qNoteOpen ? "open" : "closed";
        }

        function close(): void {
            switcherService.closeQNote();
        }
    }

    IpcHandler {
        target: "clipboard"

        function open(): void {
            switcherService.openClipboardManager();
        }

        function close(): void {
            switcherService.clipboardOpen = false;
        }

        function toggle(): string {
            if (switcherService.clipboardOpen)
                switcherService.clipboardOpen = false;
            else
                switcherService.openClipboardManager();
            return switcherService.clipboardOpen ? "open" : "closed";
        }
    }

    IpcHandler {
        target: "qtextpicker"

        function open(): void {
            switcherService.openQTextPicker();
        }

        function close(): void {
            switcherService.qTextPickerOpen = false;
        }

        function toggle(): string {
            if (switcherService.qTextPickerCapturing) {
                switcherService.cancelScreenTextCapture();
            } else if (switcherService.qTextPickerOpen) {
                switcherService.qTextPickerOpen = false;
            } else {
                switcherService.openQTextPicker();
            }
            return switcherService.qTextPickerOpen || switcherService.qTextPickerCapturing
                ? "open" : "closed";
        }

        function status(): string {
            return JSON.stringify({
                open: switcherService.qTextPickerOpen,
                capturing: switcherService.qTextPickerCapturing,
                resultLength: switcherService.qTextPickerResult.length,
                status: switcherService.qTextPickerStatus
            }, null, 2);
        }
    }

    IpcHandler {
        target: "calendar"

        function toggle(): string {
            switcherService.toggleCalendar();
            return switcherService.calendarPending ? "opening" : (switcherService.calendarOpen ? "open" : "closed");
        }

        function open(): void {
            switcherService.openCalendar();
        }

        function close(): void {
            switcherService.closeCalendar();
        }
    }

    IpcHandler {
        target: "clock"

        function open(): void {
            switcherService.openClock();
        }

        function isOpen(): bool {
            return switcherService.clockOpen;
        }

        function compact(): void {
            switcherService.showCompactClock();
        }

        function compactIsOpen(): bool {
            return switcherService.compactClockOpen;
        }

        function mediaPlaying(): bool {
            return switcherService.compactClockOnMediaPlaying && switcherService.hasPlayingMedia();
        }

        function activity(): string {
            return switcherService.closeClockOnActivity();
        }

        function close(): void {
            switcherService.requestClockClose();
        }
    }

    IpcHandler {
        target: "idle-settings"

        function isOpen(): bool {
            return switcherService.idleConfigOpen;
        }
    }

    IpcHandler {
        target: "polkit"

        function status(): string {
            var agent = polkitAgentLoader.item;
            return JSON.stringify({
                registered: agent ? agent.isRegistered : false,
                active: agent ? agent.isActive : false
            }, null, 2);
        }

        function cancel(): void {
            var agent = polkitAgentLoader.item;
            if (agent && agent.flow) {
                agent.flow.cancelAuthenticationRequest();
            }
        }
    }

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            service.toggleSelector();
        }

        function open(): void {
            service.openSelector();
        }

        function close(): void {
            service.closeSelector();
        }

        function next(): void {
            service.next();
        }

        function prev(): void {
            service.prev();
        }

        function random(): void {
            service.random();
        }

        function set(path: string): void {
            service.setWallpaper(path);
        }

        function current(): string {
            return service.currentWallpaper;
        }

        function list(): string {
            return service.wallpapers.join("\n");
        }

        function rescan(): void {
            service.refreshWallpapers();
        }

        function interval(sec: string): void {
            service.setInterval(parseInt(sec) || 0);
        }

        function status(): string {
            return JSON.stringify({
                current: service.currentWallpaper,
                total: service.wallpapers.length,
                interval: service.slideshowInterval,
                open: service.selectorOpen
            }, null, 2);
        }
    }
}
