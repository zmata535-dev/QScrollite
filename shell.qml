import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import "."

ShellRoot {
    id: root

    property var wallpaperService: service
    property bool switcherIntroActive: true
    property bool qBindkeyOpen: false
    onQBindkeyOpenChanged: if (!qBindkeyOpen) qBindkeyCapturing = false
    property bool qBindkeyCapturing: false
    readonly property bool keepSwitcherForStickyPanels:
        switcherService.qNoteOpen ||
        switcherService.qGoogleOpen ||
        switcherService.gDictCalcOpen ||
        switcherService.clipboardOpen ||
        switcherService.qTextPickerOpen ||
        switcherService.qTextPickerCapturing ||
        switcherService.colorPickerActive

    function ensureHypridleForQuickShellIdleCallbacks() {
        if (compactClockService.useNativeIdleMonitor) return;
        var signature = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE");
        var desktop = (Quickshell.env("XDG_CURRENT_DESKTOP") || "").toString().toLowerCase();
        if ((!signature || signature === "") && desktop.indexOf("hyprland") === -1) return;
        Quickshell.execDetached(["bash", "-c", "pgrep -x hypridle >/dev/null || exec hypridle"]);
    }

    readonly property bool anyOtherModuleOpen:
        (!!root.wallpaperService && root.wallpaperService.selectorOpen) ||
        (!!switcherService && (
            switcherService.open || switcherService.appMenuOpen || switcherService.appMenuPending ||
            switcherService.qSysMonOpen || switcherService.networkOpen || switcherService.bluetoothOpen ||
            switcherService.calendarOpen || switcherService.calendarPending ||
            switcherService.qTextPickerOpen || switcherService.qTextPickerCapturing ||
            switcherService.colorPickerActive || switcherService.clockOpen ||
            switcherService.clockCloseRequested || switcherService.idleConfigOpen ||
            switcherService.wallpaperToggleTimer.running
        ))

    readonly property bool compactClockBlocked: anyOtherModuleOpen ||
        (!!switcherService && switcherService.activeWorkspaceEmpty)

    function syncCompactClockVisibility() {
        if (compactClockBlocked) {
            compactClockService.dismissedManually = false
            if (compactClockService.open && !compactClockService.closing)
                compactClockService.close()
            return
        }
        if (compactClockService.enabled && !compactClockService.dismissedManually &&
                !compactClockService.open && !compactClockService.pending) {
            compactClockService.show()
        }
    }

    onCompactClockBlockedChanged: Qt.callLater(syncCompactClockVisibility)
    Component.onCompleted: {
        ensureHypridleForQuickShellIdleCallbacks()
        Qt.callLater(syncCompactClockVisibility)
    }

    function closeAllShellPanels() {
        if (wallpaperService) wallpaperService.closeSelector()
        notifications.closeCenter()
        if (switcherService) {
            switcherService.closeSwitcher(true, true)
            switcherService.closeBluetoothManager()
            switcherService.closeNetworkManager()
            switcherService.appMenuTimer.stop()
            switcherService.appMenuPending = false
            switcherService.appMenuOpen = false
            switcherService.gDictCalcOpen = false
            switcherService.qSysMonOpen = false
            switcherService.qNoteOpen = false
            switcherService.qGoogleOpen = false
            switcherService.clipboardOpen = false
            switcherService.qTextPickerOpen = false
            switcherService.qBindkeyOpen = false
            switcherService.closeCalendar(true)
            switcherService.clockOpenTimer.stop()
            switcherService.requestClockClose(true)
            switcherService.idleConfigOpen = false
            switcherService.forceCardsRight = false
            switcherService.forceCardsLeft = false
            switcherService.spreadCardsMode = false
        }
        compactClockService.close()
        root.qBindkeyCapturing = false
        root.qBindkeyOpen = false
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: (!!root.wallpaperService && root.wallpaperService.selectorOpen) || notifications.notificationCenterOpen ||
            compactClockService.open || compactClockService.pending || (root.qBindkeyOpen && !root.qBindkeyCapturing) ||
            (!!switcherService && (
                switcherService.open || switcherService.bluetoothOpen || switcherService.networkOpen || switcherService.appMenuOpen ||
                switcherService.appMenuPending || switcherService.gDictCalcOpen || switcherService.qSysMonOpen ||
                switcherService.qNoteOpen || switcherService.qGoogleOpen || switcherService.clipboardOpen || switcherService.qTextPickerOpen ||
                switcherService.calendarOpen || switcherService.calendarPending || switcherService.clockOpen ||
                switcherService.idleConfigOpen))
        onActivated: {
            if (notifications.notificationCenterOpen) {
                notifications.closeCenter()
                return
            }
            if (switcherService && (switcherService.calendarOpen || switcherService.calendarPending)) {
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
        active: !!root.wallpaperService && root.wallpaperService.selectorOpen

        WallpaperSelector {
            service: root.wallpaperService
            windowSwitcherService: switcherService
        }
    }

    PolkitAgent {
        id: polkitAgent
        onIsRegisteredChanged: console.log("[PolkitAgent] Registered:", isRegistered)
        onAuthenticationRequestStarted: console.log("[PolkitAgent] Request started. Action:", flow ? flow.actionId : "")
    }

    LazyLoader {
        active: polkitAgent.isActive && polkitAgent.flow !== null

        PolkitDialog {
            agent: polkitAgent
        }
    }

    CompactClockService {
        id: compactClockService
        notificationService: notifications
        idleConfigOpen: !!switcherService && switcherService.idleConfigOpen
        clockOpen: !!switcherService && switcherService.clockOpen
        canOpen: !root.compactClockBlocked
        onOpeningRequested: {
            if (!switcherService) return;
            switcherService.closeSwitcher();
            switcherService.appMenuTimer.stop();
            switcherService.appMenuPending = false;
            switcherService.appMenuOpen = false;
            switcherService.closeCalendar();
            switcherService.clockOpenTimer.stop();
            if (switcherService.clockOpen) switcherService.requestClockClose();
            switcherService.idleConfigOpen = false;
            switcherService.wallpaperToggleTimer.stop();
            if (root.wallpaperService) root.wallpaperService.closeSelector();
        }
        onOpenCalendarRequested: switcherService.openCalendarFromCompactClock()
        onRaiseRequested: switcherService.raiseCardModule("compactclock")
        onOpenClockRequested: {
            if (compactClockService.open)
                compactClockService.close(true)
            switcherService.openClock()
        }
        onCloseClockOnActivityRequested: switcherService.closeClockOnActivity()
    }

    WindowSwitcherService {
        id: switcherService
        wallpaperService: root.wallpaperService
        notificationService: notifications
        sessionService: compactClockService
        clipboardHistory: compactClockService.clipboardHistory
        externalCompactClockBusy: (compactClockService.open && !compactClockService.closing) || compactClockService.pending
        idleClockTimeout: compactClockService.idleClockTimeout
        compactClockOnMediaPlaying: compactClockService.compactClockOnMediaPlaying
        clockCardEnabled: compactClockService.clockCardEnabled
        useNativeIdleMonitor: compactClockService.useNativeIdleMonitor
        idleLockTimeout: compactClockService.idleLockTimeout
        idleClockTextColor: compactClockService.idleClockTextColor
        idleDateTextColor: compactClockService.idleDateTextColor
        localWeatherLocation: compactClockService.localWeatherLocation
        idleClockTextSize: compactClockService.idleClockTextSize
        clockCardBackgroundOpacity: compactClockService.clockCardBackgroundOpacity
        clockShatterAnimationEnabled: compactClockService.clockShatterAnimationEnabled
        clockSlideAnimationEnabled: compactClockService.clockSlideAnimationEnabled
        showRssUsage: compactClockService.showRssUsage
        emptyWorkspaceAction: compactClockService.emptyWorkspaceAction
        appSwitcherAutoHideTimeout: compactClockService.appSwitcherAutoHideTimeout
        columnWidthSmall: compactClockService.columnWidthSmall
        columnWidthMedium: compactClockService.columnWidthMedium
        columnWidthLarge: compactClockService.columnWidthLarge
    }

    NotificationService {
        id: notifications
        switcherService: switcherService
    }

    Connections {
        target: Quickshell
        Component.onCompleted: compactClockService.rememberClipboardText(Quickshell.clipboardText)
        function onClipboardTextChanged() {
            compactClockService.rememberClipboardText(Quickshell.clipboardText)
        }
    }

    Connections {
        target: switcherService
        function onQBindkeyOpenChanged() {
            if (root.qBindkeyOpen !== switcherService.qBindkeyOpen)
                root.qBindkeyOpen = switcherService.qBindkeyOpen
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
        active: !!switcherService && switcherService.open

        AppSwitcher {
            service: switcherService
        }
    }

    LazyLoader {
        active: root.switcherIntroActive

        AppSwitcherIntro {
            onHandoff: if (switcherService) switcherService.openSwitcher()
            onFinished: root.switcherIntroActive = false
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.volumeOsdVisible

        VolumeOSD {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.brightnessOsdVisible

        BrightnessOSD {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.bluetoothOpen

        BluetoothManager {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.networkOpen

        NetworkManager {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.appMenuOpen

        AppMenu {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.gDictCalcOpen

        GDictCalc {
            service: switcherService
            sessionService: compactClockService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.qSysMonOpen

        QSysMon {
            service: switcherService
        }
    }

    LazyLoader {
        active: root.qBindkeyOpen

        QBindkey {
            service: switcherService
            panelOpen: root.qBindkeyOpen
            onCloseRequested: {
                root.qBindkeyOpen = false
                if (switcherService) switcherService.closeQBindkey()
            }
            onCapturingChanged: root.qBindkeyCapturing = capturing
        }
    }

    LazyLoader {
        // Wait for qnote.json to load before QNote snapshots the notes array.
        active: !!switcherService && switcherService.qNoteOpen && switcherService.qNoteStorageReady

        QNote {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.qGoogleOpen

        QGoogle {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.clipboardOpen

        ClipboardManager {
            service: switcherService
            clipboardService: compactClockService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.qTextPickerOpen

        QTextPicker {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.qTextPickerCapturing

        QTextPickerCaptureCancel {
            service: switcherService
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.calendarOpen

        Calendar {
            service: switcherService
            compactClockOpen: compactClockService.open
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.clockOpen

        ClockCard {
            service: switcherService
        }
    }

    LazyLoader {
        active: compactClockService.open

        CompactClock {
            service: compactClockService
            windowService: switcherService
            raised: !!switcherService && switcherService.raisedCardModule === "compactclock"
        }
    }

    LazyLoader {
        active: !!switcherService && switcherService.idleConfigOpen

        QSetting {
            service: switcherService
            idleService: compactClockService
        }
    }

    HotCornerService {
        id: hotCornerService
        switcherService: switcherService
        enabled: true
    }

    Variants {
        model: Quickshell.screens
        CompactClockEdge {
            service: compactClockService
        }
    }

    Variants {
        model: Quickshell.screens
        ScreenEdge {
            side: "left"
            onTriggered: if (switcherService) switcherService.moveOpenCardsToLeft()
            onClicked: if (switcherService) switcherService.moveOpenCardsToBestView(modelData ? modelData.x : 0, modelData ? modelData.width : 1920)
        }
    }

    Variants {
        model: Quickshell.screens
        ScreenEdge {
            side: "right"
            onTriggered: if (switcherService) switcherService.moveOpenCardsToRight()
            onClicked: if (switcherService) switcherService.moveOpenCardsToBestView(modelData ? modelData.x : 0, modelData ? modelData.width : 1920)
        }
    }

    Variants {
        model: switcherService ? Quickshell.screens : []
        ScreenEdge {
            side: "bottom"
            coverage: 0.40
            layerNamespace: "quickshell-app-switcher-bottom-edge"
            onHoveredChanged: if (switcherService) switcherService.appSwitcherTriggerHovered = hovered
            onTriggered: if (switcherService) switcherService.toggleBottomSwitcher()
        }
    }

    Variants {
        model: Quickshell.screens
        HotCorner { corner: "bottom-right"; service: hotCornerService }
    }
    Variants {
        model: Quickshell.screens
        HotCorner { corner: "bottom-left"; service: hotCornerService }
    }
    Variants {
        model: Quickshell.screens
        HotCorner { corner: "top-right"; service: hotCornerService }
    }
    Variants {
        model: Quickshell.screens
        HotCorner { corner: "top-left"; service: hotCornerService }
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
            if (!hotCornerService) return "unavailable (CompactClock active)";
            return JSON.stringify({
                enabled: hotCornerService.enabled,
                activeCompositor: hotCornerService.activeCompositor,
                explicitCompositor: hotCornerService.explicitCompositor,
                detectedCompositor: hotCornerService.detectedCompositor,
                cornerSize: hotCornerService.cornerSize,
                cooldownMs: hotCornerService.cooldownMs,
                visualFeedback: hotCornerService.visualFeedback,
                corners: {
                    bottom_right: "hit: no action; left-press: switch focus right; right-press: switch focus left",
                    bottom_left: "hit: no action; left-press: switch focus left; right-press: switch focus right",
                    top_right: "hit: no action; left-click: center focused column; right-click: toggle QNote",
                    top_left: "hit: no action; left-click: toggle full-width column; right-click: toggle 36% column width"
                }
            }, null, 2);
        }

        function toggle(): string {
            if (!hotCornerService) return "unavailable (CompactClock active)";
            hotCornerService.enabled = !hotCornerService.enabled;
            return hotCornerService.enabled ? "enabled" : "disabled";
        }

        function enable(): void {
            if (!hotCornerService) return;
            hotCornerService.enabled = true;
        }

        function disable(): void {
            if (!hotCornerService) return;
            hotCornerService.enabled = false;
        }

        function setCompositor(comp: string): string {
            if (!hotCornerService) return "unavailable (CompactClock active)";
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
            if (!hotCornerService) return "unavailable (CompactClock active)";
            var ok = hotCornerService.triggerCorner(corner, "");
            return ok ? "triggered " + corner : "ignored (cooldown or disabled)";
        }

        function setSize(px: string): void {
            if (!hotCornerService) return;
            var s = parseInt(px);
            if (s > 0) hotCornerService.cornerSize = s;
        }

        function setCooldown(ms: string): void {
            if (!hotCornerService) return;
            var c = parseInt(ms);
            if (c >= 0) hotCornerService.cooldownMs = c;
        }
    }

    IpcHandler {
        target: "network"

        function open(): void {
            if (!switcherService) return;
            switcherService.openNetworkManager();
        }

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            if (switcherService.networkOpen) switcherService.closeNetworkManager();
            else switcherService.openNetworkManager();
            return switcherService.networkOpen ? "open" : "closed";
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.closeNetworkManager();
        }

        function isOpen(): bool {
            return !!switcherService && switcherService.networkOpen;
        }

        function status(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            return JSON.stringify({
                open: switcherService.networkOpen,
                connected: switcherService.networkConnected,
                type: switcherService.networkType,
                summary: switcherService.networkSummary,
                wifiEnabled: switcherService.wifiEnabled
            });
        }
    }

    IpcHandler {
        target: "switcher"

        function status(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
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
            if (!switcherService) return "unavailable (CompactClock active)";
            switcherService.toggle();
            return switcherService.open ? "open" : "closed";
        }

        function open(): void {
            if (!switcherService) return;
            switcherService.openSwitcher();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.closeSwitcher();
        }

        function togglePreview(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            switcherService.previewOnHover = !switcherService.previewOnHover;
            return switcherService.previewOnHover ? "on" : "off";
        }

        function refresh(): void {
            if (!switcherService) return;
            switcherService.refresh();
        }

        function intro(): void {
            root.switcherIntroActive = true;
        }

    }

    IpcHandler {
        target: "appmenu"

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            switcherService.toggleAppMenu();
            return switcherService.appMenuPending ? "opening" : (switcherService.appMenuOpen ? "open" : "closed");
        }

        function open(): void {
            if (!switcherService) return;
            switcherService.openAppMenu();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.appMenuTimer.stop();
            switcherService.appMenuPending = false;
            switcherService.appMenuOpen = false;
        }
    }

    IpcHandler {
        target: "gdictcalc"

        function open(): void {
            if (!switcherService) return;
            switcherService.openGDictCalc("");
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.gDictCalcOpen = false;
        }

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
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
            if (!switcherService) return;
            switcherService.openQSysMon();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.qSysMonOpen = false;
        }
    }

    IpcHandler {
        target: "qbindkey"

        function open(): void {
            if (switcherService) switcherService.openQBindkey();
            root.qBindkeyOpen = true;
        }

        function toggle(): string {
            if (root.qBindkeyOpen) {
                root.qBindkeyOpen = false;
                if (switcherService) switcherService.closeQBindkey();
            } else {
                if (switcherService) switcherService.openQBindkey();
                root.qBindkeyOpen = true;
            }
            return root.qBindkeyOpen ? "open" : "closed";
        }

        function close(): void {
            root.qBindkeyOpen = false;
            if (switcherService) switcherService.closeQBindkey();
        }
    }

    IpcHandler {
        target: "qnote"

        function open(): void {
            if (!switcherService) return;
            switcherService.openQNote();
        }

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            if (switcherService.qNoteOpen)
                switcherService.closeQNote();
            else
                switcherService.openQNote();
            return switcherService.qNoteOpen ? "open" : "closed";
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.closeQNote();
        }
    }

    IpcHandler {
        target: "qgoogle"

        function open(): void {
            if (!switcherService) return;
            switcherService.openQGoogle();
        }

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            if (switcherService.qGoogleOpen)
                switcherService.closeQGoogle();
            else
                switcherService.openQGoogle();
            return switcherService.qGoogleOpen ? "open" : "closed";
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.closeQGoogle();
        }
    }

    IpcHandler {
        target: "clipboard"

        function open(): void {
            if (!switcherService) return;
            switcherService.openClipboardManager();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.clipboardOpen = false;
        }

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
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
            if (!switcherService) return;
            switcherService.openQTextPicker();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.qTextPickerOpen = false;
        }

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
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
            if (!switcherService) return "unavailable (CompactClock active)";
            return JSON.stringify({
                open: switcherService.qTextPickerOpen,
                capturing: switcherService.qTextPickerCapturing,
                resultLength: switcherService.qTextPickerResult.length,
                status: switcherService.qTextPickerStatus
            }, null, 2);
        }
    }

    IpcHandler {
        target: "colorpicker"

        function pick(): void {
            if (!switcherService) return;
            switcherService.pickScreenColor();
        }
    }

    IpcHandler {
        target: "calendar"

        function toggle(): string {
            if (!switcherService) return "unavailable (CompactClock active)";
            switcherService.toggleCalendar();
            return switcherService.calendarPending ? "opening" : (switcherService.calendarOpen ? "open" : "closed");
        }

        function open(): void {
            if (!switcherService) return;
            switcherService.openCalendar();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.closeCalendar();
        }
    }

    IpcHandler {
        target: "clock"

        function open(): void {
            if (compactClockService.open)
                compactClockService.close(true);
            switcherService.openClock();
        }

        function isOpen(): bool {
            return !!switcherService && switcherService.clockOpen;
        }

        function compact(): void {
            compactClockService.show();
        }

        function compactIsOpen(): bool {
            return compactClockService.open;
        }

        function mediaPlaying(): bool {
            return compactClockService.onMediaPlaying && compactClockService.hasPlayingMedia();
        }

        function anyMediaPlaying(): bool {
            return compactClockService.hasPlayingMedia();
        }

        function activity(): string {
            if (!switcherService) return "unavailable";
            return switcherService.closeClockOnActivity();
        }

        function close(): void {
            if (!switcherService) return;
            switcherService.requestClockClose();
        }
    }

    IpcHandler {
        target: "idle-settings"

        function isOpen(): bool {
            return !!switcherService && switcherService.idleConfigOpen;
        }
    }

    IpcHandler {
        target: "polkit"

        function status(): string {
            return JSON.stringify({
                registered: polkitAgent.isRegistered,
                active: polkitAgent.isActive
            }, null, 2);
        }

        function cancel(): void {
            if (polkitAgent.flow) {
                polkitAgent.flow.cancelAuthenticationRequest();
            }
        }
    }

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            if (root.wallpaperService) root.wallpaperService.toggleSelector();
        }

        function open(): void {
            if (root.wallpaperService) root.wallpaperService.openSelector();
        }

        function close(): void {
            if (root.wallpaperService) root.wallpaperService.closeSelector();
        }

        function next(): void {
            if (root.wallpaperService) root.wallpaperService.next();
        }

        function prev(): void {
            if (root.wallpaperService) root.wallpaperService.prev();
        }

        function random(): void {
            if (root.wallpaperService) root.wallpaperService.random();
        }

        function set(path: string): void {
            if (root.wallpaperService) root.wallpaperService.setWallpaper(path);
        }

        function current(): string {
            return root.wallpaperService ? root.wallpaperService.currentWallpaper : "";
        }

        function list(): string {
            return root.wallpaperService ? root.wallpaperService.wallpapers.join("\n") : "";
        }

        function rescan(): void {
            if (root.wallpaperService) root.wallpaperService.refreshWallpapers();
        }

        function interval(sec: string): void {
            if (root.wallpaperService) root.wallpaperService.setInterval(parseInt(sec) || 0);
        }

        function status(): string {
            if (!root.wallpaperService) return JSON.stringify({ disabled: true }, null, 2);
            return JSON.stringify({
                current: root.wallpaperService.currentWallpaper,
                total: root.wallpaperService.wallpapers.length,
                interval: root.wallpaperService.slideshowInterval,
                open: root.wallpaperService.selectorOpen
            }, null, 2);
        }
    }
}
