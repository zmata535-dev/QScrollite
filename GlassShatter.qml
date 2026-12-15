import QtQuick

Item {
    id: root

    required property Item targetItem
    property real progress: 0
    property int seed: 1

    x: targetItem ? targetItem.x - 160 : 0
    y: targetItem ? targetItem.y - 130 : 0
    width: targetItem ? targetItem.width + 320 : 0
    height: targetItem ? targetItem.height + 260 : 0
    z: targetItem ? targetItem.z + 1 : 0
    visible: progress > 0

    property var cachedShards: []

    function rebuildShards() {
        if (!targetItem || targetItem.width <= 0 || targetItem.height <= 0) {
            cachedShards = []
            return
        }
        var w = targetItem.width + 320
        var h = targetItem.height + 260
        var cols = 5
        var rows = 4
        var originX = (w - targetItem.width) / 2
        var originY = (h - targetItem.height) / 2
        var randomState = seed >>> 0
        function randomValue() {
            randomState = (randomState * 1664525 + 1013904223) >>> 0
            return randomState / 4294967296
        }

        var points = []
        for (var y = 0; y <= rows; y++) {
            points[y] = []
            for (var x = 0; x <= cols; x++) {
                var px = originX + targetItem.width * x / cols
                var py = originY + targetItem.height * y / rows
                if (x > 0 && x < cols) px += (randomValue() - 0.5) * targetItem.width / cols * 0.36
                if (y > 0 && y < rows) py += (randomValue() - 0.5) * targetItem.height / rows * 0.36
                points[y][x] = { x: px, y: py }
            }
        }

        var triangles = []
        for (var row = 0; row < rows; row++) {
            for (var col = 0; col < cols; col++) {
                var a = points[row][col]
                var b = points[row][col + 1]
                var c = points[row + 1][col]
                var d = points[row + 1][col + 1]
                if ((row + col) % 2 === 0) triangles.push([a, b, d], [a, d, c])
                else triangles.push([a, b, c], [b, d, c])
            }
        }

        var descriptors = []
        for (var i = 0; i < triangles.length; i++) {
            var tri = triangles[i]
            var cx = (tri[0].x + tri[1].x + tri[2].x) / 3
            var cy = (tri[0].y + tri[1].y + tri[2].y) / 3
            var dx = cx - w / 2
            var dy = cy - h / 2
            var length = Math.sqrt(dx * dx + dy * dy) || 1
            var delay = randomValue() * 0.2
            var speed = 65 + randomValue() * 115
            var vx = dx / length * speed + (randomValue() - 0.5) * 80
            var vy = dy / length * speed + (randomValue() - 0.5) * 50
            var rotSpeed = (randomValue() - 0.5) * 1.8
            var fillStyle = randomValue() > 0.55 ? "#17202f" : "#263548"
            descriptors.push({
                cx: cx,
                cy: cy,
                rx: [tri[0].x - cx, tri[1].x - cx, tri[2].x - cx],
                ry: [tri[0].y - cy, tri[1].y - cy, tri[2].y - cy],
                delay: delay,
                invSpan: 1 / (1 - delay),
                vx: vx,
                vy: vy,
                rotSpeed: rotSpeed,
                fillStyle: fillStyle
            })
        }
        cachedShards = descriptors
    }

    onSeedChanged: rebuildShards()
    onTargetItemChanged: rebuildShards()
    Component.onCompleted: rebuildShards()

    Connections {
        target: root.targetItem
        function onWidthChanged() { root.rebuildShards() }
        function onHeightChanged() { root.rebuildShards() }
    }

    Loader {
        anchors.fill: parent
        active: root.progress > 0

        sourceComponent: Canvas {
            id: shards
            anchors.fill: parent

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (root.progress <= 0 || !root.targetItem) return

                var list = root.cachedShards
                ctx.strokeStyle = "#718096"
                ctx.lineWidth = 1.25
                for (var i = 0; i < list.length; i++) {
                    var s = list[i]
                    var p = Math.max(0, Math.min(1, (root.progress - s.delay) * s.invSpan))
                    var ox = p * s.vx
                    var oy = p * s.vy + p * p * 88
                    var rot = p * s.rotSpeed
                    var cosR = Math.cos(rot)
                    var sinR = Math.sin(rot)
                    var cx = s.cx
                    var cy = s.cy

                    ctx.beginPath()
                    for (var v = 0; v < 3; v++) {
                        var px = cx + s.rx[v] * cosR - s.ry[v] * sinR + ox
                        var py = cy + s.rx[v] * sinR + s.ry[v] * cosR + oy
                        if (v === 0) ctx.moveTo(px, py)
                        else ctx.lineTo(px, py)
                    }
                    ctx.closePath()
                    ctx.globalAlpha = (1 - p) * 0.62
                    ctx.fillStyle = s.fillStyle
                    ctx.fill()
                    ctx.globalAlpha = 0.48 * (1 - p)
                    ctx.stroke()
                }
                ctx.globalAlpha = 1
            }

            Connections {
                target: root
                function onProgressChanged() { shards.requestPaint() }
                function onCachedShardsChanged() { if (root.progress > 0) shards.requestPaint() }
            }
        }
    }
}
