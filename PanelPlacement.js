.pragma library

function switcherActive(service) {
    return !!service && (!!service.open || !!service.appSwitcherHovered)
}

function focusedWindowIsLeft(service, screenX, screenWidth) {
    if (!service || service.activeCompositor !== "hyprland") return false
    var activeId = String(service.activeWindowId || "")
    var workspaces = service.workspaces || []
    for (var i = 0; i < workspaces.length; i++) {
        var windows = workspaces[i].windows || []
        for (var j = 0; j < windows.length; j++) {
            var window = windows[j]
            if (String(window.id) !== activeId) continue
            if (Number(window.width || 0) <= 0) return false
            var windowCenterX = Number(window.x || 0) + Number(window.width || 0) / 2
            return windowCenterX < Number(screenX || 0) + Number(screenWidth || 0) / 2
        }
    }
    return false
}

function oppositeTargetX(service, screenX, screenWidth, panelWidth, margin, panelId) {
    var gap = Number(margin || 12)
    if (service && service.spreadCardsMode && panelId && service._spreadTargets
            && service._spreadTargets[panelId] !== undefined) {
        return service._spreadTargets[panelId]
    }
    if (service && service.forceCardsLeft) {
        return gap
    }
    if (service && service.forceCardsRight) {
        return Number(screenWidth) - Number(panelWidth) - gap
    }
    return focusedWindowIsLeft(service, screenX, screenWidth)
        ? Number(screenWidth) - Number(panelWidth) - gap
        : gap
}

function computeSpreadTargets(service, openCards, screenX, screenWidth, margin, gap) {
    var W = Number(screenWidth || 1920)
    var m = Number(margin || 12)
    var g = Number(gap || 12)
    var availW = Math.max(100, W - 2 * m)
    var sumW = 0
    for (var i = 0; i < openCards.length; i++) sumW += openCards[i].width
    var totalNeeded = sumW + (openCards.length - 1) * g

    var targets = ({})
    if (totalNeeded <= availW) {
        var startX = focusedWindowIsLeft(service, Number(screenX || 0), W)
            ? (W - m - totalNeeded)
            : m
        var curX = startX
        for (var j = 0; j < openCards.length; j++) {
            targets[openCards[j].id] = Math.round(curX)
            curX += openCards[j].width + g
        }
    } else if (sumW <= availW) {
        var tightGap = Math.max(0, (availW - sumW) / (openCards.length - 1))
        var curX2 = m
        for (var k = 0; k < openCards.length; k++) {
            targets[openCards[k].id] = Math.round(curX2)
            curX2 += openCards[k].width + tightGap
        }
    } else {
        var overlap = (sumW - availW) / (openCards.length - 1)
        var curX3 = m
        for (var n = 0; n < openCards.length; n++) {
            var maxX = Math.max(m, W - m - openCards[n].width)
            var pos = (n === openCards.length - 1) ? maxX : Math.max(m, Math.min(curX3, maxX))
            targets[openCards[n].id] = Math.round(pos)
            curX3 += openCards[n].width - overlap
        }
    }
    return targets
}

function entryX(targetX, screenWidth, panelWidth, screenX, margin) {
    var gap = Number(margin || 12)
    return Number(targetX) + Number(panelWidth) / 2 > Number(screenWidth) / 2
        ? Number(screenWidth) + gap
        : -Number(panelWidth) - gap
}

function leftEntryX(screenX, panelWidth, margin) {
    return -Number(panelWidth || 0) - Number(margin || 12)
}
