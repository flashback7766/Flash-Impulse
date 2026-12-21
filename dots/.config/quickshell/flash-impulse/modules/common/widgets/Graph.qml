import QtQuick
import qs.modules.common

Canvas {
    id: root
    enum Alignment { Left, Right }

    required property list<real> values
    property int points: values.length
    property color color: Impulse.accent
    property real fillOpacity: 0.26
    property var alignment: Graph.Alignment.Left
    property real strokeWidth: 2
    // A series change (e.g. CPU to RAM) is distinct from a new sample.
    property int series: 0
    property int lastSeries: -1
    property var previous: []
    property var samples: []
    property int previousSlots: 0
    property int slots: 0
    property real progress: 1

    // Batch dependent bindings, including both halves of a network sample.
    // Retain only the visible part of the history, not the service's full array.
    onValuesChanged: Qt.callLater(refresh)
    onPointsChanged: Qt.callLater(refresh)
    onSeriesChanged: Qt.callLater(refresh)
    Component.onCompleted: Qt.callLater(refresh)
    onColorChanged: requestPaint()
    onAlignmentChanged: requestPaint()
    onFillOpacityChanged: requestPaint()
    onProgressChanged: requestPaint()
    onVisibleChanged: if (!visible) {
        advance.stop()
        progress = 1
    }

    function refresh() {
        const n = Math.max(0, Math.min(points, values.length))
        const start = alignment === Graph.Alignment.Right ? values.length - n : 0
        const incoming = values.slice(start, start + n)
        if (lastSeries === series && slots === points && samples.length === n
            && incoming.every((v, i) => samples[i] === v)) return
        advance.stop()
        previous = samples
        previousSlots = slots
        samples = incoming
        slots = points
        const canSlide = lastSeries === series && Impulse.continuous && visible && !!Window.window?.visible
            && previous.length >= 2 && (n === previous.length || n === previous.length + 1)
        lastSeries = series
        if (canSlide) advance.start()
        else {
            progress = 1
            requestPaint()
        }
    }

    ImpulseMove { id: advance; target: root; property: "progress"; from: 0; to: 1; time: 265 }

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        const n = samples.length
        if (!n || width < 2 || height < 2) return
        const right = alignment === Graph.Alignment.Right
        const dx = (width - 2) / Math.max(1, slots - 1)
        const left = 1 + (right ? slots - n : 0) * dx
        const t = progress
        const shift = t < 1 && previous.length === n ? 1 : 0
        const oldDx = (width - 2) / Math.max(1, previousSlots - 1)
        const oldLeft = 1 + (right ? previousSlots - previous.length : 0) * oldDx
        let firstX = left, lastX = left
        ctx.strokeStyle = color
        ctx.lineWidth = strokeWidth
        ctx.lineJoin = "round"
        ctx.beginPath()
        // Each peak travels left intact. The extra point exits through the
        // left edge as the newest one enters from the right.
        for (let i = -shift; i < n; i++) {
            const oldIndex = i + shift
            let x = left + i * dx
            let v = samples[i] ?? previous[0]
            if (t < 1) {
                x = (oldLeft + oldIndex * oldDx) * (1 - t) + x * t
                v = (previous[oldIndex] ?? v) * (1 - t) + v * t
            }
            const y = height - 1 - Math.min(1, Math.max(0, v)) * (height - 2)
            if (i === -shift) {
                firstX = x
                ctx.moveTo(x, y)
            } else ctx.lineTo(x, y)
            lastX = x
            if (n === 1) ctx.lineTo(x + (right ? -3 : 3), y)
        }
        ctx.stroke()
        if (!fillOpacity) return
        ctx.lineTo(lastX, height)
        ctx.lineTo(firstX, height)
        ctx.closePath()
        ctx.fillStyle = Qt.alpha(color, fillOpacity)
        ctx.fill()
    }
}
