import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

QtObject {
    id: root

    property var switcherService: null
    property var unread: []
    property var toasts: []
    property bool doNotDisturb: dndSettings.enabled
    property int timeoutSeconds: dndSettings.timeoutSeconds
    property bool notificationCenterOpen: false
    readonly property int unreadCount: unread.length

    property var dndFile: FileView {
        path: (Quickshell.env("HOME") || "") + "/.config/quickshell/notification-settings.json"
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: dndSettings
            property bool enabled: false
            property int timeoutSeconds: 3
        }
    }

    function accept(notification) {
        var item = {
            id: notification.id,
            appName: notification.appName || "Notification",
            desktopEntry: notification.desktopEntry || "",
            appIcon: notification.appIcon || "",
            summary: notification.summary || "",
            body: notification.body || "",
            urgency: notification.urgency,
            notification: notification
        };

        var nextUnread = unread.slice(0);
        var nextToastsBase = toasts;
        if (item.appName === "QColorPicker") {
            nextUnread = nextUnread.filter(function(entry) { return entry.appName !== "QColorPicker"; });
            nextToastsBase = nextToastsBase.filter(function(entry) { return entry.appName !== "QColorPicker"; });
        }
        var replaced = false;
        for (var i = 0; i < nextUnread.length; i++) {
            if (nextUnread[i].id === item.id) {
                nextUnread[i] = item;
                replaced = true;
                break;
            }
        }
        if (!replaced) {
            nextUnread.push(item);
            if (nextUnread.length > 200) {
                var evicted = nextUnread.shift();
                if (evicted && evicted.notification) evicted.notification.dismiss();
                if (evicted) removeToast(evicted.id);
            }
        }
        unread = nextUnread;

        if (!doNotDisturb) {
            var nextToasts = removeFrom(nextToastsBase, item.id);
            nextToasts.push(item);
            toasts = nextToasts;
        }
    }

    function removeFrom(array, id) {
        var result = [];
        for (var i = 0; i < array.length; i++) {
            if (array[i].id !== id) result.push(array[i]);
        }
        return result;
    }

    function removeToast(id) {
        var next = removeFrom(toasts, id);
        if (next.length !== toasts.length) toasts = next;
    }

    function openCenter() {
        notificationCenterOpen = true;
    }

    function closeCenter() {
        notificationCenterOpen = false;
    }

    function dismissAllUnread() {
        var pending = unread.slice(0);
        unread = [];
        toasts = [];
        for (var i = 0; i < pending.length; i++) {
            if (pending[i].notification) {
                pending[i].notification.tracked = false;
                pending[i].notification.dismiss();
            }
        }
        if (notificationServer && notificationServer.trackedNotifications && notificationServer.trackedNotifications.values) {
            var tracked = notificationServer.trackedNotifications.values.slice(0);
            for (var j = 0; j < tracked.length; j++) {
                if (tracked[j]) {
                    tracked[j].tracked = false;
                    tracked[j].dismiss();
                }
            }
        }
    }

    function markRead(id) {
        var next = removeFrom(unread, id);
        if (next.length !== unread.length) unread = next;
        removeToast(id);
    }

    function markReadIfSame(notification) {
        if (!notification) return;
        for (var i = 0; i < unread.length; i++) {
            if (unread[i].id === notification.id && unread[i].notification === notification) {
                markRead(notification.id);
                return;
            }
        }
        for (var j = 0; j < toasts.length; j++) {
            if (toasts[j].id === notification.id && toasts[j].notification === notification) {
                removeToast(notification.id);
                return;
            }
        }
    }

    function activate(item) {
        if (!item) return;
        var notification = item.notification;
        markRead(item.id);
        notificationCenterOpen = false;
        var invoked = false;
        var actions = notification ? notification.actions : [];
        for (var i = 0; actions && i < actions.length; i++) {
            var action = actions[i];
            if (action && action.identifier === "default") {
                action.invoke();
                invoked = true;
                break;
            }
        }
        if (!invoked && notification && !notification.resident) {
            notification.dismiss();
        }
        Qt.callLater(function() {
            if (root.switcherService)
                root.switcherService.focusNotificationSender(item);
        });
    }

    function dismiss(item) {
        if (!item) return;
        markRead(item.id);
        if (item.notification) item.notification.dismiss();
    }

    function toggleDnd() {
        dndSettings.enabled = !dndSettings.enabled;
        if (!dndSettings.enabled && unread.length > 0) {
            toasts = unread.slice(-5);
        }
    }

    function setTimeoutSeconds(value) {
        dndSettings.timeoutSeconds = Math.max(1, Math.min(3600, Math.round(Number(value))));
    }

    property var notificationServer: NotificationServer {
        actionsSupported: true
        persistenceSupported: true
        keepOnReload: true
        onNotification: function(notification) {
            notification.tracked = true;
            notification.closed.connect(function() {
                root.markReadIfSame(notification);
            });
            root.accept(notification);
        }
    }
}
