pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root
    required property var items
    required property bool settled
    required property bool filtering
    required property bool inFolder
    signal activate(int index)
    signal context(int index, real x, real y)
    signal dropped(int from, int to, string mode)
    signal dismiss()

    readonly property int columns: Math.max(1, Math.min(inFolder ? 4 : 7, Math.floor(width / 145)))
    readonly property int rows: Math.max(1, Math.min(inFolder ? 3 : 5, Math.floor(height / 124)))
    readonly property int capacity: columns * rows
    readonly property int pages: Math.max(1, Math.ceil(items.length / capacity))
    readonly property int cellHeight: Math.floor(Math.min(211, height / rows))
    readonly property int cellWidth: Math.floor(Math.min(248, width * (width < 760 ? 0.96 : 0.86) / columns))
    readonly property int iconSize: Math.max(28, Math.floor(Math.min(116, cellWidth * 0.64, cellHeight * 0.61)))
    readonly property int labelSize: iconSize < 80 ? 13 : iconSize < 100 ? 14 : 16
    readonly property int originX: Math.round((width - columns * cellWidth) / 2)
    readonly property int originY: Math.round((height - rows * cellHeight) / 2)
    property real position: 0
    property int page: 0
    property int selected: -1
    property real swipeStart: 0
    property bool tracking: false
    property real wheelDistance: 0
    property bool wheelStepped: false
    ImpulseMove { id: slide; target: root; property: "position"; time: 295 }

    onPagesChanged: if (page >= pages) go(pages - 1, -1, false)
    onCapacityChanged: if (selected >= 0) go(Math.floor(selected / capacity), selected, false)
    onItemsChanged: {
        wheelStop.stop()
        wheelDistance = 0
        wheelStepped = false
        pointer.cancel()
        // A new filter or folder replaces the model. The preceding pages
        // no longer exist, so never slide through them to reach page zero.
        go(page, Math.min(selected, items.length - 1), false)
    }

    function dragBy(pixels) {
        if (!tracking) {
            slide.stop()
            swipeStart = position
            tracking = true
        }
        const edge = (pixels > 0 && page === 0) || (pixels < 0 && page === pages - 1)
        position = swipeStart - pixels * (edge ? 0.13 : 1) / Math.max(1, width)
    }

    function go(next, index = -1, animate = true) {
        tracking = false
        page = Math.max(0, Math.min(pages - 1, next))
        selected = index
        pointer.hoverIndex = -1
        if (animate && slide.running && slide.to === page) return
        slide.stop()
        if (!animate || !Impulse.motion || position === page) {
            position = page
            return
        }
        slide.to = page
        slide.start()
    }

    function navigate(key) {
        if (!items.length) return
        const first = page * capacity
        const delta = key === Qt.Key_PageUp ? -1 : key === Qt.Key_PageDown ? 1 : 0
        if (delta) {
            const target = Math.min(pages - 1, Math.max(0, page + delta))
            if (target !== page) go(target, target * capacity)
            return
        }
        let index = selected
        if (key === Qt.Key_Home) index = 0
        else if (key === Qt.Key_End) index = items.length - 1
        else if (selected < 0) index = first
        else if (key === Qt.Key_Down) index += columns
        else if (key === Qt.Key_Up) index -= columns
        else index += key === Qt.Key_Left || key === Qt.Key_Backtab ? -1 : 1
        index = Math.max(0, Math.min(items.length - 1, index))
        go(Math.floor(index / capacity), index)
    }

    function menuAt(index) {
        if (!items[index]) return
        const cell = index % capacity
        context(index, originX + (cell % columns + 0.5) * cellWidth, originY + (Math.floor(cell / columns) + 0.5) * cellHeight)
    }

    function wheel(event) {
        event.accepted = true
        if (pages < 2 || pointer.dragging) return
        const pixels = event.pixelDelta
        const delta = pixels.x || pixels.y ? pixels : event.angleDelta
        const amount = Math.abs(delta.x) > Math.abs(delta.y) ? delta.x : delta.y
        if (!amount) return
        if (!pixels.x && !pixels.y && Math.abs(amount) >= 120 && event.phase === Qt.NoScrollPhase) {
            go(page - Math.sign(amount))
            return
        }
        wheelStop.restart()
        if (wheelStepped) return
        wheelDistance += amount
        if (Math.abs(wheelDistance) >= 68) {
            go(page - Math.sign(wheelDistance))
            wheelStepped = true
        } else {
            dragBy(wheelDistance)
        }
    }
    Timer {
        id: wheelStop
        interval: 145
        onTriggered: {
            root.wheelDistance = 0
            root.wheelStepped = false
            if (!pointer.pressed && root.tracking) root.go(root.page, root.selected)
        }
    }

    // Don't allocate or discard adjacent pages in the middle of a reversal.
    property bool preloaded: false
    Timer {
        interval: 80
        running: root.settled && !root.preloaded && root.pages > 1
        onTriggered: root.preloaded = true
    }
    // Wait for the Wayland configure and the search bar insets to settle.
    // At 0 × 0 the grid would briefly construct one page per application.
    property bool sized: false
    function prepare() {
        if (width > 0 && height > 1) sized = true
    }
    onWidthChanged: if (!sized) Qt.callLater(prepare)
    onHeightChanged: if (!sized) Qt.callLater(prepare)
    Repeater {
        model: root.sized ? root.pages : 0
        delegate: Loader {
            id: sheet
            required property int index
            readonly property int start: index * root.capacity
            // Build the selected page first. Preload neighbors in spare
            // frames once the entrance is complete, unless already paging.
            active: index === root.page || visible || (root.preloaded && Math.abs(index - root.position) <= 1.01)
            asynchronous: index !== root.page && !visible
            visible: Math.abs(index - root.position) < 1
            x: (index - root.position) * root.width
            width: root.width
            height: root.height
            sourceComponent: Item {
                Repeater {
                    model: Math.max(0, Math.min(root.capacity, root.items.length - sheet.start))
                    delegate: Item {
                        id: tile
                        required property int index
                        readonly property int at: sheet.start + index
                        readonly property var app: root.items[at]
                        readonly property bool hover: pointer.hoverIndex === at && !pointer.dragging
                        readonly property bool current: root.selected === at
                        readonly property bool down: pointer.pressIndex === at && !pointer.moved
                        readonly property bool group: pointer.target === at && pointer.mode === "group"
                        x: root.originX + (index % root.columns) * root.cellWidth
                        y: root.originY + Math.floor(index / root.columns) * root.cellHeight
                        width: root.cellWidth
                        height: root.cellHeight
                        opacity: pointer.dragging && pointer.pressIndex === at ? 0.22 : 1
                        Accessible.role: Accessible.Button
                        Accessible.name: app?.name ?? ""
                        Accessible.onPressAction: root.activate(at)

                        Rectangle {
                            anchors.centerIn: parent
                            height: Math.min(parent.height - 4, root.iconSize + root.labelSize * 3.2)
                            width: Math.min(parent.width - 8, Math.max(height, label.implicitWidth + 24))
                            radius: Math.round(Math.min(26, height * 0.15))
                            color: tile.current || tile.group ? "#35ffffff" : "#1cffffff"
                            border.width: 1
                            border.color: tile.group ? Impulse.warm : tile.current ? "#aaffffff" : "transparent"
                            opacity: tile.current || tile.hover || tile.group ? 1 : 0
                            Behavior on opacity { ImpulseMove { time: 140 } }
                        }
                        DrawerIcon {
                            id: picture
                            app: tile.app
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.round((parent.height - height - root.labelSize * 1.9) / 2)
                            width: root.iconSize
                            height: width
                            scale: tile.down ? 0.92 : tile.group ? 0.80 : tile.hover ? 1.055 : 1
                            Behavior on scale { ImpulseMove { time: tile.down ? 85 : 175 } }
                        }
                        StyledText {
                            id: label
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: picture.y + picture.height + (root.iconSize < 80 ? 3 : 7)
                            width: parent.width - 12
                            text: (tile.app?.name ?? "").replace(/([a-z])([A-Z])/g, "$1\u200b$2")
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            maximumLineCount: 2
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                            color: "#ffffff"
                            font.pixelSize: root.labelSize
                            font.weight: Font.DemiBold
                            font.variableAxes: ({"wght": 560, "opsz": 14})
                            style: Text.Raised
                            styleColor: "#58000000"
                        }
                        Rectangle {
                            visible: pointer.target === tile.at && !tile.group
                            x: pointer.mode === "after" ? parent.width - width : 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: root.iconSize
                            radius: 2
                            color: Impulse.warm
                        }
                    }
                }
            }
        }
    }

    // One pointer grab survives page changes while dragging an icon.
    MouseArea {
        id: pointer
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: dragging ? Qt.ClosedHandCursor : hoverIndex >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        pressAndHoldInterval: 420
        property real startX
        property real startY
        property int pressIndex: -1
        property int hoverIndex: -1
        property bool moved: false
        property bool held: false
        property bool dragging: false
        property int target: -1
        property string mode: ""
        property int edge: 0

        function hit(x, y, loose) {
            // Use the page currently under the pointer, including mid-swipe.
            const sheet = Math.floor(root.position + x / Math.max(1, width))
            if (sheet < 0 || sheet >= root.pages) return -1
            x -= (sheet - root.position) * width
            const col = Math.floor((x - root.originX) / root.cellWidth)
            const row = Math.floor((y - root.originY) / root.cellHeight)
            if (col < 0 || col >= root.columns || row < 0 || row >= root.rows) return -1
            const i = sheet * root.capacity + row * root.columns + col
            if (i >= root.items.length) return -1
            if (loose) return i
            const dx = Math.abs(x - root.originX - (col + 0.5) * root.cellWidth)
            // Include the whole label, even when it wraps to a second line.
            // Leave only the gutters and the empty rows as dismiss targets.
            const dy = y - root.originY - (row + 0.5) * root.cellHeight
            const top = (root.iconSize + root.labelSize * 1.9) / 2
            const bottom = root.iconSize / 2 + root.labelSize * 1.9 + 7
            return dx <= root.cellWidth / 2 - 4 && dy >= -top - 6 && dy <= bottom ? i : -1
        }
        function cancel() {
            edge = 0
            target = -1
            hoverIndex = -1
            pressIndex = -1
            moved = false
            held = false
            dragging = false
            if (root.tracking) root.go(root.page, root.selected)
        }
        function updateDrop() {
            edge = mouseX < 40 ? -1 : mouseX > width - 40 ? 1 : 0
            const i = hit(mouseX, mouseY, true)
            target = i === pressIndex ? -1 : i
            const dx = mouseX - root.originX - (i % root.columns + 0.5) * root.cellWidth
            mode = Math.abs(dx) < root.iconSize * 0.37 && !root.items[pressIndex]?.members
                ? "group" : dx < 0 ? "before" : "after"
        }
        Timer {
            interval: 510
            running: pointer.dragging && pointer.edge !== 0
            repeat: true
            onTriggered: {
                root.go(root.page + pointer.edge)
                pointer.updateDrop()
            }
        }

        onWheel: event => root.wheel(event)
        onExited: hoverIndex = -1
        onCanceled: cancel()
        onPressed: event => {
            startX = event.x
            startY = event.y
            pressIndex = hit(startX, startY, false)
            moved = false
            held = false
        }
        // A swipe that already took over must not turn into a reorder on
        // a slow device. Allow a little more jitter for a resting finger.
        onPressAndHold: if (!moved) held = true
        onPositionChanged: event => {
            if (!pressed) {
                if (root.settled) hoverIndex = hit(event.x, event.y, false)
                return
            }
            if (!(pressedButtons & Qt.LeftButton)) return
            const dx = event.x - startX
            const mouse = event.source === Qt.MouseEventNotSynthesized
            if (!moved && Math.hypot(dx, event.y - startY) < (mouse || held ? 10 : 16)) return
            if (!moved) {
                moved = true
                dragging = !root.filtering && !root.inFolder && pressIndex >= 0 && (held || mouse)
            }
            if (dragging) {
                updateDrop()
            } else {
                root.dragBy(dx)
            }
        }
        onReleased: event => {
            const from = pressIndex
            const to = target
            const drop = mode
            const reorder = dragging
            const swipe = moved
            const menu = held || event.button === Qt.RightButton
            const dx = event.x - startX
            const end = hit(event.x, event.y, false)
            cancel()
            if (reorder) {
                if (to >= 0) root.dropped(from, to, drop)
                else if (end < 0 && event.y > root.originY && event.y < height - root.originY
                    && event.x > root.originX && event.x < width - root.originX && hit(event.x, event.y, true) < 0)
                    root.dropped(from, -1, "after")
            } else if (swipe) {
                if (Math.abs(dx) > Math.min(110, width * 0.13)) root.go(root.page - Math.sign(dx))
            } else if (from === end) {
                if (from < 0) root.dismiss()
                else if (menu) root.context(from, event.x, event.y)
                else root.activate(from)
            }
        }
    }

    Loader {
        active: pointer.dragging
        x: pointer.mouseX - width / 2
        y: pointer.mouseY - height / 2
        width: root.iconSize
        height: width
        sourceComponent: DrawerIcon { app: root.items[pointer.pressIndex]; scale: 1.08 }
    }
}
