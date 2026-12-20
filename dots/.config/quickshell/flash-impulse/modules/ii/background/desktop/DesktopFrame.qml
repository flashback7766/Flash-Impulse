pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// Draggable and resizable frame for desktop widgets inside a pre-inset usable area.
// Renders no card background; caller content fills `body` via the default `content` alias.
Item {
    id: root

    required property var entry
    required property bool editing
    required property bool snap
    required property string label
    required property int minW
    required property int minH

    default property alias content: body.data

    signal placed(real px, real py, real pw, real ph)
    signal removeRequested()

    readonly property int _grid: 16
    readonly property int _magnet: 10

    readonly property real _parentW: parent ? parent.width : 0
    readonly property real _parentH: parent ? parent.height : 0
    readonly property real _effMinW: _parentW > 0 ? Math.min(minW, _parentW) : minW
    readonly property real _effMinH: _parentH > 0 ? Math.min(minH, _parentH) : minH

    // 0: idle, 1: dragging, 2: resizing
    property int _mode: 0
    readonly property bool _gesturing: _mode !== 0
    property point _origin: Qt.point(0, 0)
    property rect _initial: Qt.rect(0, 0, 0, 0)
    property rect _preview: Qt.rect(0, 0, 0, 0)

    readonly property real _rawW: _gesturing ? _preview.width : Number(entry?.w ?? minW)
    readonly property real _rawH: _gesturing ? _preview.height : Number(entry?.h ?? minH)
    readonly property real _rawX: _gesturing ? _preview.x : Number(entry?.x ?? 0)
    readonly property real _rawY: _gesturing ? _preview.y : Number(entry?.y ?? 0)

    width: _parentW > 0 ? Math.min(Math.max(_effMinW, _rawW), _parentW) : Math.max(minW, _rawW)
    height: _parentH > 0 ? Math.min(Math.max(_effMinH, _rawH), _parentH) : Math.max(minH, _rawH)
    x: _parentW > 0 ? Math.max(0, Math.min(_rawX, _parentW - width)) : _rawX
    y: _parentH > 0 ? Math.max(0, Math.min(_rawY, _parentH - height)) : _rawY
    z: _gesturing ? 10 : (editing ? 1 : 0)

    onEditingChanged: if (!editing) _cancelGesture()

    function _snapPos(raw, span, size) {
        if (span <= 0) return Math.round(Math.max(0, raw))
        const maxPos = Math.max(0, span - size)
        const clamped = Math.max(0, Math.min(raw, maxPos))
        if (!root.snap) return Math.round(clamped)

        const targets = [0, maxPos, maxPos / 2]
        const half = span / 2
        if (half <= maxPos) targets.push(half)
        if (half - size >= 0 && half - size <= maxPos) targets.push(half - size)

        let best = clamped
        let bestDist = _magnet + 1
        for (let i = 0; i < targets.length; ++i) {
            const d = Math.abs(clamped - targets[i])
            if (d < bestDist) {
                bestDist = d
                best = targets[i]
            }
        }
        if (bestDist <= _magnet)
            return Math.round(Math.max(0, Math.min(best, maxPos)))

        const gridded = Math.round(clamped / _grid) * _grid
        return Math.round(Math.max(0, Math.min(gridded, maxPos)))
    }

    function _snapSize(raw, origin, span, minSize) {
        if (span <= 0) return Math.round(Math.max(minSize, raw))
        const maxSize = Math.max(0, span - origin)
        const effMin = Math.min(minSize, maxSize)
        const clamped = Math.max(effMin, Math.min(raw, maxSize))
        if (!root.snap) return Math.round(clamped)

        const targets = [effMin, maxSize]
        const toCenter = span / 2 - origin
        if (toCenter >= effMin && toCenter <= maxSize) targets.push(toCenter)
        const symmetric = span - 2 * origin
        if (symmetric >= effMin && symmetric <= maxSize) targets.push(symmetric)

        let best = clamped
        let bestDist = _magnet + 1
        for (let i = 0; i < targets.length; ++i) {
            const d = Math.abs(clamped - targets[i])
            if (d < bestDist) {
                bestDist = d
                best = targets[i]
            }
        }
        if (bestDist <= _magnet)
            return Math.round(Math.max(effMin, Math.min(best, maxSize)))

        const gridded = Math.round(clamped / _grid) * _grid
        return Math.round(Math.max(effMin, Math.min(gridded, maxSize)))
    }

    function _beginGesture(mode, sourceItem, mx, my) {
        if (!root.editing || !root.parent) return
        _origin = sourceItem.mapToItem(root.parent, mx, my)
        _initial = Qt.rect(root.x, root.y, root.width, root.height)
        _preview = _initial
        _mode = mode
    }

    function _updateGesture(sourceItem, mx, my) {
        if (!_gesturing || !root.parent) return
        const pt = sourceItem.mapToItem(root.parent, mx, my)
        const dx = pt.x - _origin.x
        const dy = pt.y - _origin.y
        if (_mode === 1) {
            const nx = _snapPos(_initial.x + dx, _parentW, _initial.width)
            const ny = _snapPos(_initial.y + dy, _parentH, _initial.height)
            _preview = Qt.rect(nx, ny, _initial.width, _initial.height)
        } else if (_mode === 2) {
            const nw = _snapSize(_initial.width + dx, _initial.x, _parentW, root.minW)
            const nh = _snapSize(_initial.height + dy, _initial.y, _parentH, root.minH)
            _preview = Qt.rect(_initial.x, _initial.y, nw, nh)
        }
    }

    function _commitGesture() {
        if (!_gesturing) return
        const fx = root.x
        const fy = root.y
        const fw = root.width
        const fh = root.height
        const changed = Math.abs(fx - _initial.x) >= 0.5
            || Math.abs(fy - _initial.y) >= 0.5
            || Math.abs(fw - _initial.width) >= 0.5
            || Math.abs(fh - _initial.height) >= 0.5
        if (changed) root.placed(fx, fy, fw, fh)
        _mode = 0
    }

    function _cancelGesture() {
        _mode = 0
    }

    // Caller widget body — receives all input directly in normal mode.
    Item {
        id: body
        anchors.fill: parent
    }

    // Edit-mode overlay — disabled immediately when !editing so body keeps all input.
    Item {
        id: overlay
        anchors.fill: parent
        visible: opacity > 0
        opacity: root.editing ? 1 : 0
        enabled: root.editing
        Behavior on opacity {
            NumberAnimation { duration: Impulse.ms(140); easing.type: Easing.OutCubic }
        }

        // Full-frame drag surface
        MouseArea {
            id: dragArea
            anchors.fill: parent
            enabled: root.editing
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            cursorShape: root._mode === 1 ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            onPressed: mouse => root._beginGesture(1, dragArea, mouse.x, mouse.y)
            onPositionChanged: mouse => root._updateGesture(dragArea, mouse.x, mouse.y)
            onReleased: root._commitGesture()
            onCanceled: root._cancelGesture()
        }

        // Thin highlight border (no background fill)
        Rectangle {
            id: borderFrame
            anchors.fill: parent
            radius: Impulse.cardRadius
            color: "transparent"
            border.width: root._gesturing ? 1.5 : 1
            border.color: root._gesturing
                ? Impulse.accent
                : (dragArea.containsMouse || resizeArea.containsMouse || removeBtn.hovered
                    ? Qt.alpha(Impulse.accent, 0.78)
                    : Qt.alpha(Impulse.accent, 0.42))
            Behavior on border.color {
                ColorAnimation { duration: Impulse.ms(120) }
            }
        }

        // Remove button (top-right, large touch target with minimal visual chip)
        ImpulseButton {
            id: removeBtn
            anchors.rightMargin: -18
            anchors.topMargin: -18
            anchors.top: parent.top
            anchors.right: parent.right
            width: Math.min(Impulse.touchHeight, root.width * 0.5)
            height: Math.min(Impulse.touchHeight, root.height * 0.5)
            enabled: root.editing
            opacity: 1
            padding: 0
            Accessible.name: root.label.length > 0 ? "Remove " + root.label : "Remove"
            onClicked: root.removeRequested()

            background: Item {}
            contentItem: Item {
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: Impulse.iconGap
                    anchors.rightMargin: Impulse.iconGap
                    width: 24
                    height: 24
                    radius: Impulse.controlRadius
                    color: removeBtn.down
                        ? Impulse.field
                        : (removeBtn.hovered ? Impulse.warmTint : Qt.alpha(Impulse.card, 0.92))
                    border.width: 1
                    border.color: removeBtn.hovered ? Impulse.accent : Impulse.line
                    Behavior on color { ColorAnimation { duration: Impulse.ms(110) } }
                    Behavior on border.color { ColorAnimation { duration: Impulse.ms(110) } }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 15
                        color: removeBtn.hovered ? Impulse.accent : Impulse.muted
                    }
                }
            }
        }

        // Resize handle (bottom-right, large touch target with minimal corner grip)
        MouseArea {
            id: resizeArea
            anchors.rightMargin: -18
            anchors.bottomMargin: -18
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: Math.min(Impulse.touchHeight, root.width * 0.5)
            height: Math.min(Impulse.touchHeight, root.height * 0.5)
            enabled: root.editing
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            cursorShape: Qt.SizeFDiagCursor

            onPressed: mouse => root._beginGesture(2, resizeArea, mouse.x, mouse.y)
            onPositionChanged: mouse => root._updateGesture(resizeArea, mouse.x, mouse.y)
            onReleased: root._commitGesture()
            onCanceled: root._cancelGesture()

            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: Impulse.iconGap
                anchors.bottomMargin: Impulse.iconGap
                width: 24
                height: 24
                radius: Impulse.controlRadius
                color: root._mode === 2
                    ? Impulse.warmTint
                    : (resizeArea.containsMouse ? Impulse.surface : Qt.alpha(Impulse.card, 0.92))
                border.width: 1
                border.color: (root._mode === 2 || resizeArea.containsMouse)
                    ? Impulse.accent
                    : Impulse.line
                Behavior on color { ColorAnimation { duration: Impulse.ms(110) } }
                Behavior on border.color { ColorAnimation { duration: Impulse.ms(110) } }

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "south_east"
                    iconSize: 14
                    color: (root._mode === 2 || resizeArea.containsMouse)
                        ? Impulse.accent
                        : Impulse.muted
                }
            }
        }
    }
}
