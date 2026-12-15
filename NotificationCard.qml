import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications

Rectangle {
    id: card

    required property var itemData
    required property var service
    property bool showGlow: false
    property bool showTooltip: false
    property int cardPadding: 10
    property int iconSize: 28
    property int titleSize: 11
    property int bodySize: 10
    property string dismissGlyph: "✕"
    property int dismissPixelSize: 11
    property bool dismissAlignTop: false

    readonly property var urgencyPalette: ({
        critical: { border: "#b91c1c", title: "#fecaca", body: "#fca5a5", bg: "#b0450a0a", bgHover: "#b05c1010" },
        low:      { border: "#91b99e", title: "#cde7d6", body: "#bcd9c8", bg: "#b02c4138", bgHover: "#b0374f43" },
        normal:   { border: "#a2b0d1", title: "#d8def0", body: "#c5cfe2", bg: "#b030384b", bgHover: "#b03a455c" }
    })

    readonly property var style: {
        if (!itemData) return urgencyPalette.normal
        if (itemData.urgency === NotificationUrgency.Critical) return urgencyPalette.critical
        if (itemData.urgency === NotificationUrgency.Low) return urgencyPalette.low
        return urgencyPalette.normal
    }

    color: cardMouse.containsMouse ? style.bgHover : style.bg
    border.color: style.border
    border.width: 1

    Loader {
        active: card.showGlow
        anchors.fill: parent
        sourceComponent: GlowBorder {
            targetItem: card
            asChild: true
            cornerRadius: card.radius
            spread: 3
            glowColor: card.style.border
            accentGlowColor: card.style.border
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: card.cardPadding
        spacing: 10

        Image {
            Layout.preferredWidth: card.iconSize
            Layout.preferredHeight: card.iconSize
            sourceSize: Qt.size(card.iconSize, card.iconSize)
            asynchronous: true
            source: card.itemData && card.itemData.appIcon ? Quickshell.iconPath(card.itemData.appIcon, true) : ""
            fillMode: Image.PreserveAspectFit
            visible: status === Image.Ready
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3

            Text {
                Layout.fillWidth: true
                text: card.itemData ? (card.itemData.appName + (card.itemData.summary ? " · " + card.itemData.summary : "")) : ""
                color: card.style.title
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: card.titleSize
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                Layout.fillHeight: true
                text: card.itemData ? card.itemData.body : ""
                color: card.style.body
                linkColor: "#93c5fd"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: card.bodySize
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
                textFormat: Text.StyledText
                onLinkActivated: function(link) { Qt.openUrlExternally(link) }
            }
        }

        Rectangle {
            Layout.alignment: card.dismissAlignTop ? Qt.AlignTop : Qt.AlignVCenter
            implicitWidth: 24
            implicitHeight: 24
            radius: 6
            color: dismissMouse.containsMouse ? (card.showGlow ? card.style.border : "#3b1e28") : "transparent"
            Text {
                anchors.centerIn: parent
                text: card.dismissGlyph
                color: card.showGlow
                    ? card.style.title
                    : (dismissMouse.containsMouse ? "#ffb3ba" : "#8092ab")
                font.pixelSize: card.dismissPixelSize
            }
            MouseArea {
                id: dismissMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.service.dismiss(card.itemData)
            }
        }
    }

    MouseArea {
        id: cardMouse
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton)
                card.service.activate(card.itemData)
            else
                card.service.dismiss(card.itemData)
        }
        ShellToolTip {
            parent: cardMouse
            visible: card.showTooltip && cardMouse.containsMouse
            text: card.itemData ? ("Left-click to focus " + card.itemData.appName + " · right-click to dismiss") : ""
        }
    }
}
