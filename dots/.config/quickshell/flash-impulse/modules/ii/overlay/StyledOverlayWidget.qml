pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas

/*
 * To make an overlay widget:
 * 1. Create a modules/overlay/<yourWidget>/<YourWidget>.qml, using this as the base class and declare your widget content as contentItem
 * 2. Add an entry to OverlayContext.availableWidgets with identifier=<yourWidgetIdentifier>
 * 3. Add an entry in Persistent.states.overlay.<yourWidgetIdentifier> with x, y, width, height, pinned, clickthrough properties set to reasonable defaults
 * 4. Add an entry in OverlayWidgetDelegateChooser with roleValue=<yourWidgetIdentifier> and Declare your widget in there
 * Use existing entries as reference.
 */
AbstractOverlayWidget {
    id: root

    // To be defined by subclasses
    required property Item contentItem
    property bool fancyBorders: true
    property bool showCenterButton: false
    property bool showClickabilityButton: true

    // Defaults n stuff
    required property var modelData
    readonly property string identifier: modelData.identifier
    readonly property string materialSymbol: modelData.materialSymbol ?? "widgets"
    property string title: modelData.title
    property var persistentStateEntry: Persistent.states.overlay[identifier]
    property real radius: Impulse.panelRadius
    property real minimumWidth: contentItem.implicitWidth
    property real minimumHeight: contentItem.implicitHeight
    property real resizeMargin: 8
    property real padding: Impulse.iconGap
    property real contentRadius: radius - padding

    readonly property bool open: Persistent.states.overlay.open.includes(identifier)
    readonly property bool actuallyPinned: pinned && open
    readonly property bool actuallyClickable: !clickthrough && actuallyPinned
    readonly property Region inputRegion: Region { item: root.contentItem }
    onActuallyClickableChanged: if (inputRegion) OverlayContext.registerRegion(inputRegion, actuallyClickable)
    Component.onCompleted: OverlayContext.registerRegion(inputRegion, actuallyClickable)
    Component.onDestruction: OverlayContext.registerRegion(inputRegion, false)

    pinned: persistentStateEntry.pinned
    clickthrough: persistentStateEntry.clickthrough
    visible: actuallyPinned || OverlayContext.reveal > 0
    opacity: !actuallyPinned ? OverlayContext.reveal : !clickthrough ? 1
        : Config.options.overlay.clickthroughOpacity + (1 - Config.options.overlay.clickthroughOpacity) * OverlayContext.reveal

    // Only the frame owns move/resize gestures. Sliders and text selection
    // inside the widget keep their entire pointer sequence.
    property bool resizable: true
    property int edgeX: 0
    property int edgeY: 0
    property point origin
    property rect initial
    property rect preview
    property bool moving: false
    readonly property bool resizing: moving && (edgeX !== 0 || edgeY !== 0)
    draggable: GlobalStates.overlayOpen
    drag.target: undefined
    hoverEnabled: draggable
    preventStealing: true
    animateXPos: !moving
    animateYPos: !moving
    z: moving ? 3 : 1
    function edge(value, extent) {
        return !resizable ? 0 : value < resizeMargin ? -1 : value > extent - resizeMargin ? 1 : 0;
    }
    cursorShape: {
        if (!draggable) return Qt.ArrowCursor;
        const dx = moving ? edgeX : edge(mouseX, width);
        const dy = moving ? edgeY : edge(mouseY, height);
        if (dx && dy) return dx === dy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor;
        if (dx) return Qt.SizeHorCursor;
        if (dy) return Qt.SizeVerCursor;
        if (moving) return Qt.ClosedHandCursor;
        return mouseY <= titleBar.height + resizeMargin ? Qt.OpenHandCursor : Qt.ArrowCursor;
    }

    function bounded(value, limit) {
        return Math.round(Math.max(0, Math.min(value, limit)));
    }
    x: bounded(moving ? preview.x : persistentStateEntry.x, (parent?.width ?? width) - width)
    y: bounded(moving ? preview.y : persistentStateEntry.y, (parent?.height ?? height) - height)
    implicitWidth: Math.min(contentColumn.implicitWidth + resizeMargin * 2, parent?.width ?? Infinity)
    implicitHeight: Math.min(contentColumn.implicitHeight + resizeMargin * 2, parent?.height ?? Infinity)

    Connections {
        target: OverlayContext
        function onRequestCenter(identifier) {
            if (identifier === root.identifier) root.center();
        }
    }

    onPressed: event => {
        if (!draggable) return;
        edgeX = edge(event.x, width);
        edgeY = edge(event.y, height);
        if (!edgeX && !edgeY && event.y > titleBar.height + resizeMargin) return;
        origin = mapToItem(parent, event.x, event.y);
        initial = Qt.rect(x, y, contentContainer.width, contentContainer.height);
        preview = initial;
        moving = true;
    }
    onPositionChanged: event => {
        if (!moving) return;
        const pt = mapToItem(parent, event.x, event.y);
        const dx = pt.x - origin.x;
        const dy = pt.y - origin.y;
        if (!resizing) {
            preview = Qt.rect(initial.x + dx, initial.y + dy, initial.width, initial.height);
            return;
        }
        const frameWidth = width - contentContainer.width;
        const frameHeight = height - contentContainer.height;
        const maxWidth = edgeX < 0 ? initial.x + initial.width : parent.width - initial.x - frameWidth;
        const maxHeight = edgeY < 0 ? initial.y + initial.height : parent.height - initial.y - frameHeight;
        const w = edgeX ? Math.min(maxWidth, Math.max(minimumWidth, initial.width + edgeX * dx)) : initial.width;
        const h = edgeY ? Math.min(maxHeight, Math.max(minimumHeight, initial.height + edgeY * dy)) : initial.height;
        preview = Qt.rect(initial.x + (edgeX < 0 ? initial.width - w : 0),
            initial.y + (edgeY < 0 ? initial.height - h : 0), w, h);
    }
    onReleased: {
        if (!moving) return;
        savePosition();
        moving = false;
    }
    onCanceled: moving = false
    onDraggableChanged: if (!draggable) moving = false

    function close() {
        Persistent.states.overlay.open = Persistent.states.overlay.open.filter(type => type !== root.identifier);
    }

    function togglePinned() {
        persistentStateEntry.pinned = !persistentStateEntry.pinned;
    }

    function toggleClickthrough() {
        persistentStateEntry.clickthrough = !persistentStateEntry.clickthrough;
    }

    function savePosition(xPos = root.x, yPos = root.y, width = contentContainer.width, height = contentContainer.height) {
        persistentStateEntry.x = Math.round(xPos);
        persistentStateEntry.y = Math.round(yPos);
        persistentStateEntry.width = Math.round(width);
        persistentStateEntry.height = Math.round(height);
    }

    function center() {
        const targetX = (root.parent.width - contentColumn.width) / 2 - root.resizeMargin
        const targetY = (root.parent.height - contentContainer.height) / 2 - titleBar.implicitHeight + border.border.width - root.resizeMargin
        root.savePosition(targetX, targetY);
    }

    Rectangle {
        id: border
        anchors {
            fill: parent
            margins: root.resizeMargin
        }
        color: Qt.alpha(Impulse.base, root.fancyBorders ? OverlayContext.reveal : 0)
        radius: root.radius
        border.color: Qt.alpha(Impulse.line, Impulse.line.a * OverlayContext.reveal)

        ColumnLayout {
            id: contentColumn
            z: root.fancyBorders ? 0 : -1
            anchors.fill: parent
            spacing: 0

            // Title bar
            Rectangle {
                id: titleBar
                opacity: OverlayContext.reveal
                enabled: GlobalStates.overlayOpen
                Layout.fillWidth: true
                implicitWidth: titleBarRow.implicitWidth + root.padding * 2
                implicitHeight: titleBarRow.implicitHeight + root.padding * 2
                color: root.fancyBorders ? "transparent" : Impulse.base
                radius: root.radius

                RowLayout {
                    id: titleBarRow
                    anchors {
                        fill: parent
                        margins: root.padding
                    }
                    spacing: Impulse.textGap

                    MaterialSymbol {
                        text: root.materialSymbol
                        color: Impulse.accent
                        Layout.leftMargin: 6
                        iconSize: 20
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: 4
                    }

                    ImpulseText {
                        Layout.fillWidth: true
                        text: root.title
                        elide: Text.ElideRight
                    }

                    TitlebarButton {
                        visible: root.showCenterButton
                        materialSymbol: "recenter"
                        onClicked: root.center()
                        label: Translation.tr("Center")
                    }

                    TitlebarButton {
                        visible: (root.pinned && root.showClickabilityButton)
                        materialSymbol: "mouse"
                        toggled: !root.clickthrough
                        onClicked: root.toggleClickthrough()
                        label: Translation.tr("Clickable when pinned")
                    }

                    TitlebarButton {
                        materialSymbol: "keep"
                        toggled: root.pinned
                        onClicked: root.togglePinned()
                        label: (root.pinned ? Translation.tr("Unpin") : Translation.tr("Pin"))
                    }

                    TitlebarButton {
                        materialSymbol: "close"
                        onClicked: root.close()
                        label: Translation.tr("Close")
                    }
                }
            }

            // Content
            Item {
                id: contentContainer
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: root.fancyBorders ? root.padding : 0
                Layout.topMargin: -border.border.width // Border of a rectangle is drawn inside its bounds, so we do this to make the gap not too big
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                implicitWidth: root.resizing ? root.preview.width : Math.max(root.persistentStateEntry.width, root.minimumWidth)
                implicitHeight: root.resizing ? root.preview.height : Math.max(root.persistentStateEntry.height, root.minimumHeight)
                children: [root.contentItem]
            }
        }
    }


    component TitlebarButton: ImpulseButton {
        id: titlebarButton
        required property string materialSymbol
        required property string label
        Accessible.name: label
        StyledToolTip { text: titlebarButton.label }
        implicitHeight: contentItem.implicitHeight
        implicitWidth: implicitHeight
        padding: 0

        contentItem: Item {
            anchors.centerIn: parent
            implicitWidth: 38
            implicitHeight: Impulse.rowHeight

            MaterialSymbol {
                id: iconWidget
                anchors.centerIn: parent
                iconSize: 20
                text: titlebarButton.materialSymbol
                fill: titlebarButton.toggled
                color: titlebarButton.toggled ? Impulse.accent : Impulse.muted
            }
        }
    }
}
