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

    onValuesChanged: requestPaint()
    onPointsChanged: requestPaint()
    onColorChanged: requestPaint()
    onAlignmentChanged: requestPaint()
    onFillOpacityChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        const n = Math.min(points, values.length);
        if (!n || width < 2 || height < 2) return;
        const dx = (width - 2) / Math.max(1, points - 1);
        const right = alignment === Graph.Alignment.Right;
        const start = right ? values.length - n : 0;
        const firstX = 1 + (right ? points - n : 0) * dx;
        const lastX = firstX + (n - 1) * dx;
        ctx.strokeStyle = color;
        ctx.lineWidth = 2;
        ctx.lineJoin = "round";
        ctx.beginPath();
        for (let i = 0; i < n; i++) {
            const value = Math.min(1, Math.max(0, values[start + i]));
            const y = height - 1 - value * (height - 2);
            if (!i) ctx.moveTo(firstX, y);
            else ctx.lineTo(firstX + i * dx, y);
            if (n === 1) ctx.lineTo(firstX + (right ? -3 : 3), y);
        }
        // Close only the fill. A vertical stroke at the oldest point
        // would imply a jump from zero before the first measurement.
        ctx.stroke();
        ctx.lineTo(lastX, height);
        ctx.lineTo(firstX, height);
        ctx.closePath();
        ctx.fillStyle = Qt.alpha(color, fillOpacity);
        ctx.fill();
    }
}
