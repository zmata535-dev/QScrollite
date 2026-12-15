import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: window

    required property var modelData
    property var service

    screen: modelData

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell-wallpaper"
    exclusionMode: ExclusionMode.Ignore

    color: "#0a0c14"

    Item {
        id: crossfadeContainer
        anchors.fill: parent

        property bool showingFirst: true
        property string targetUrl: ""
        readonly property string activeWallpaper: window.service ? window.service.currentWallpaper : ""

        onActiveWallpaperChanged: applyWallpaper(activeWallpaper)

        component WallpaperFrame: Image {
            id: frame
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(Math.max(1, window.screen ? window.screen.width : 1),
                                Math.max(1, window.screen ? window.screen.height : 1))
            cache: false
            smooth: true

            Behavior on opacity {
                NumberAnimation {
                    duration: 600
                    easing.type: Easing.InOutCubic
                    onRunningChanged: {
                        if (!running && frame.opacity === 0 && frame.source.toString() !== crossfadeContainer.targetUrl)
                            frame.source = "";
                    }
                }
            }

            onStatusChanged: {
                if (status === Image.Ready && source.toString() === crossfadeContainer.targetUrl)
                    crossfadeContainer.activateFrame(frame);
            }
        }

        WallpaperFrame { id: img1; opacity: 1 }
        WallpaperFrame { id: img2; opacity: 0 }

        function activateFrame(frame) {
            var isFirst = (frame === img1);
            if (showingFirst === isFirst && frame.opacity === 1) return;
            img1.opacity = isFirst ? 1 : 0;
            img2.opacity = isFirst ? 0 : 1;
            showingFirst = isFirst;
        }

        function applyWallpaper(path) {
            if (!path) return;
            var url = path.startsWith("file://") ? path : "file://" + path;
            if (url === targetUrl) return;
            targetUrl = url;

            var nextFrame = showingFirst ? img2 : img1;
            nextFrame.source = url;
            if (nextFrame.status === Image.Ready)
                activateFrame(nextFrame);
        }

        Component.onCompleted: {
            if (activeWallpaper) applyWallpaper(activeWallpaper);
        }
    }
}
