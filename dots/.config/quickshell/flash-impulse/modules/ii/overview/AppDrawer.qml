pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "drawer.js" as Drawer

Item {
    id: root
    required property real progress
    property bool toolsOpen: false
    property bool launched: false
    function showTools() {
        toolsOpen = true
    }
    readonly property var prefs: Config.options.launcher
    readonly property var apps: Drawer.catalog(AppSearch.list, prefs.pinnedApps)
    readonly property var board: Drawer.arrange(apps, prefs.pinnedApps, prefs.layout)
    readonly property var folder: folderIndex >= 0 ? board.tiles[folderIndex] : null
    readonly property bool inFolder: !!folder?.members
    onFolderChanged: if (folder?.members) folderPanel.shownFolder = folder
    readonly property string query: {
        const prefix = Config.options.search.prefix.app
        return (prefix && input.text.startsWith(prefix) ? input.text.slice(prefix.length) : input.text).trim()
    }
    readonly property var results: query ? Drawer.search(apps, query) : inFolder ? folder.members : board.tiles
    property int folderIndex: -1
    property int returnPage: 0
    readonly property int topSpace: Math.round(Math.max(65, Math.min(height * 0.107, 142)))
    readonly property int bottomSpace: Math.round(Math.max(50, Math.min(height * 0.085, 106)))
    enabled: GlobalStates.searchOpen

    function browse(index) {
        if (index >= 0) returnPage = grid.page
        folderIndex = index
        grid.go(index >= 0 ? 0 : returnPage, -1, false)
        input.forceActiveFocus()
        if (Impulse.motion) settle.restart()
    }

    function dismiss() {
        if (toolsOpen) {
            toolsOpen = false
            input.clear()
            input.forceActiveFocus()
        } else if (rename.visible) rename.close()
        else if (menu.visible) menu.close()
        else if (input.text.length) input.clear()
        else if (inFolder) browse(-1)
        else GlobalStates.searchOpen = false
    }

    function launch(entry) {
        if (!entry || !GlobalStates.searchOpen) return
        launched = true
        GlobalStates.searchOpen = false
        AppSearch.launch(entry)
    }

    function activate(index) {
        const item = results[index]
        if (item?.members) browse(index)
        else launch(item?.entry)
    }

    function edit(folder, action, value) {
        const changed = Drawer.editFolder(board, folder, action, value)
        if (inFolder && action !== "rename") browse(-1)
        prefs.layout = changed
    }

    function pin(item) {
        const pins = Array.from(prefs.pinnedApps, Drawer.idOf)
        const index = pins.indexOf(item.id)
        if (index < 0) {
            if (inFolder) edit(folder, "extract", item.id)
            pins.push(item.id)
        } else pins.splice(index, 1)
        prefs.pinnedApps = pins
        grid.go(0, query && results.length ? 0 : -1, false)
    }

    function filter() {
        if (!GlobalStates.searchOpen) return
        const p = Config.options.search.prefix
        if ([p.math, p.action, p.clipboard, p.emojis, p.webSearch, p.shellCommand]
                .some(prefix => prefix && input.text.startsWith(prefix))) {
            showTools()
            return
        }
        if (inFolder) folderIndex = -1
        grid.go(0, query && results.length ? 0 : -1, false)
    }

    function key(event) {
        if (input.inputMethodComposing || !GlobalStates.searchOpen) return
        const k = event.key
        const selected = grid.selected >= 0 ? grid.selected : grid.page * grid.capacity
        if (k === Qt.Key_Escape) dismiss()
        else if (event.modifiers & Qt.ControlModifier && k === Qt.Key_Space) showTools()
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (!event.isAutoRepeat) activate(selected)
        } else if (k === Qt.Key_Menu || (k === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier)) {
            grid.menuAt(selected)
        } else if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) &&
                [Qt.Key_Left, Qt.Key_Right, Qt.Key_Down, Qt.Key_Up, Qt.Key_Tab,
                 Qt.Key_Backtab, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Home, Qt.Key_End].includes(k)) {
            grid.navigate(k)
        } else return
        event.accepted = true
    }

    Connections {
        target: GlobalStates
        function onSearchOpenChanged() {
            // Loader destruction resets the page and query on a full close.
            // On a quick reversal keep the same content under the pointer.
            if (GlobalStates.searchOpen) {
                // A launch consumes its query. A fresh invocation during
                // that exit must not append to an old app name or command.
                if (root.launched || root.toolsOpen) {
                    root.launched = false
                    root.toolsOpen = false
                    root.folderIndex = -1
                    input.clear()
                    grid.go(0, -1, false)
                }
                input.forceActiveFocus()
            } else {
                menu.close()
                rename.close()
            }
        }
    }

    DrawerBackdrop {
        id: backdrop
        anchors.fill: parent
        opacity: root.progress
        aim: touch.active ? touch.point.position : hover.hovered ? hover.point.position
            : Qt.point(width / 2, height / 2)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.dismiss()
        onWheel: event => grid.wheel(event)
    }

    Rectangle {
        id: search
        visible: !root.toolsOpen
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.topSpace * 0.55 - height / 2)
        transform: Translate { y: 10 * (1 - root.progress) }
        width: Math.min(parent.width - 32, input.text.length ? 396 : 292)
        height: Impulse.touchHeight
        radius: 14
        color: "#53141920"
        border.color: input.text ? "#86ffffff" : "#48ffffff"
        opacity: root.inFolder ? 0 : root.progress
        Behavior on width { ImpulseMove { time: 205 } }
        Behavior on border.color { ColorAnimation { duration: Impulse.ms(150) } }

        MaterialSymbol {
            id: magnifier
            anchors.verticalCenter: parent.verticalCenter
            x: input.text || input.preeditText ? 14 : Math.round((parent.width - prompt.implicitWidth - width - 8) / 2)
            iconSize: 20
            color: "#f3ffffff"
            text: "search"
            Behavior on x { ImpulseMove { time: 155 } }
        }
        ImpulseText {
            id: prompt
            anchors { verticalCenter: parent.verticalCenter; left: magnifier.right; leftMargin: Impulse.gap }
            text: Translation.tr("Search apps")
            color: "#eeffffff"
            visible: !input.text && !input.preeditText
            font.pixelSize: 16
        }
        MouseArea {
            anchors.fill: parent
            onClicked: input.forceActiveFocus()
        }
        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 44; rightMargin: 42 }
            clip: true
            focus: true
            selectByMouse: true
            cursorVisible: activeFocus && (!!text || !!preeditText)
            verticalAlignment: TextInput.AlignVCenter
            color: "white"
            selectionColor: Impulse.warm
            selectedTextColor: Impulse.warmInk
            font.family: Appearance.font.family.main
            font.pixelSize: 16
            Accessible.name: prompt.text
            onTextChanged: root.filter()
            Keys.onPressed: event => root.key(event)
        }
        MouseArea {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: Impulse.touchHeight
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            ToolTip.text: Translation.tr("Commands and tools") + "  ·  Ctrl+Space"
            ToolTip.delay: 520
            ToolTip.visible: containsMouse
            onClicked: root.showTools()
        }
        MouseArea {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: Impulse.touchHeight
            visible: input.text.length > 0
            cursorShape: Qt.PointingHandCursor
            onClicked: input.clear()
            MaterialSymbol { anchors.centerIn: parent; text: "cancel"; iconSize: 20; color: "white"; fill: 1 }
        }
    }

    Rectangle {
        id: folderPanel
        anchors.centerIn: parent
        // Keep the outgoing panel's dimensions and title until its fade ends.
        property var shownFolder: null
        enabled: root.inFolder
        readonly property int count: shownFolder?.members?.length ?? 0
        width: Math.min(root.width - 28, 42 + Math.min(4, Math.max(2, count)) * 184)
        height: Math.min(root.height - 60, 120 + Math.min(3, Math.ceil(count / Math.max(1, Math.min(4, Math.floor(width / 145))))) * 174)
        radius: 30
        color: "#871a1c22"
        border.color: "#30ffffff"
        property real expansion: root.inFolder ? 1 : 0
        Behavior on expansion { ImpulseMove { time: 160 } }
        opacity: expansion * root.progress
        scale: 0.94 + 0.06 * opacity
        visible: opacity > 0 && !root.toolsOpen

        ImpulseText {
            anchors { top: parent.top; topMargin: 16; horizontalCenter: parent.horizontalCenter }
            width: parent.width - 110
            height: 40
            color: "white"
            horizontalAlignment: Text.AlignHCenter
            text: folderPanel.shownFolder?.name ?? ""
            font.pixelSize: 23
            weight: 650
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: rename.start(root.folder)
            }
        }
        MouseArea {
            x: 10
            y: 14
            width: 44
            height: 44
            cursorShape: Qt.PointingHandCursor
            onClicked: root.browse(-1)
            MaterialSymbol { anchors.centerIn: parent; color: "white"; text: "arrow_back"; iconSize: 23 }
        }
    }

    DrawerGrid {
        id: grid
        visible: !root.toolsOpen
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.inFolder ? folderPanel.width : parent.width
        height: Math.max(1, root.inFolder ? folderPanel.height - 120 : parent.height - root.topSpace - root.bottomSpace)
        y: root.inFolder ? folderPanel.y + 64 : root.topSpace
        items: root.results
        settled: root.progress === 1
        filtering: !!root.query
        inFolder: root.inFolder
        clip: root.inFolder
        opacity: root.inFolder ? folderPanel.opacity : root.progress
        scale: root.inFolder ? folderPanel.scale : 0.9375 + 0.0625 * root.progress
        transform: Translate { id: shift }
        // Lift once when switching modes. Typing more characters must not
        // continually reset the entire grid to the start of the animation.
        onFilteringChanged: if (settled && Impulse.motion && !settle.running) settle.start()
        ImpulseMove { id: settle; target: shift; property: "y"; from: 5; to: 0; time: 180 }

        onActivate: index => root.activate(index)
        onContext: (index, px, py) => menu.show(items[index], x + px, y + py)
        onDismiss: root.dismiss()
        onDropped: (from, to, mode) => {
            const result = Drawer.move(root.board, root.prefs.pinnedApps, from, to, mode, Translation.tr("New folder"))
            if (!result) return
            root.prefs.layout = result.layout
            root.prefs.pinnedApps = result.pins
            if (Impulse.motion) settle.restart()
        }
    }

    Column {
        visible: !root.toolsOpen && !root.results.length
        opacity: root.progress
        anchors.centerIn: parent
        spacing: Impulse.gap
        MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#deffffff"
            iconSize: 46
            text: "search_off"
        }
        ImpulseText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.query ? Translation.tr("No matching apps") : Translation.tr("No applications found")
            color: "white"
            weight: 630
            font.pixelSize: 20
        }
        ImpulseText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Translation.tr("Commands and tools") + "  ·  Ctrl+Space"
            color: "#dbffffff"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.showTools()
            }
        }
    }

    Row {
        id: dots
        anchors.horizontalCenter: parent.horizontalCenter
        y: grid.y + grid.height + ((root.inFolder ? 56 : root.bottomSpace) - height) * 0.42
        opacity: root.progress
        transform: Translate { y: -8 * (1 - root.progress) }
        visible: !root.toolsOpen && grid.pages > 1
        readonly property int count: Math.max(1, Math.min(grid.pages, Math.floor(root.width / 32) - 2, 13))
        readonly property int start: Math.min(grid.pages - count, Math.max(0, grid.page - Math.floor(count / 2)))
        Repeater {
            model: dots.count
            delegate: MouseArea {
                id: dot
                required property int index
                readonly property int number: dots.start + index
                readonly property real amount: Math.max(0, 1 - Math.abs(grid.position - number))
                height: Impulse.touchHeight
                width: 32
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: grid.go(number)
                onWheel: event => grid.wheel(event)
                Accessible.role: Accessible.Button
                Accessible.name: (number + 1) + " / " + grid.pages
                Accessible.onPressAction: grid.go(number)
                Rectangle {
                    anchors.centerIn: parent
                    height: 8
                    width: 8 + 12 * dot.amount
                    radius: 4
                    opacity: dot.containsMouse ? 1 : 0.42 + dot.amount * 0.58
                    color: "white"
                    scale: dot.containsMouse ? 1.2 : 1
                    Behavior on scale { ImpulseMove { time: 130 } }
                }
            }
        }
    }

    // Switching Wayland surfaces after the first prefix key loses input
    // while the compositor transfers focus. Stay in this surface instead.
    Loader {
        active: root.toolsOpen
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(0, search.y - Appearance.sizes.elevationMargin)
        opacity: root.progress
        focus: active
        sourceComponent: SearchWidget {
            Keys.onEscapePressed: root.dismiss()
        }
        onLoaded: {
            item.setSearchingText(input.text)
            item.focusFirstItem()
            item.focusSearchInput()
        }
    }

    // Observe above the grid. The mouse regions on the tiles and the
    // search field otherwise block hover events from reaching the paper.
    Item {
        anchors.fill: parent
        enabled: backdrop.tracking
        HoverHandler { id: hover; blocking: false }
        PointHandler { id: touch; target: null; acceptedDevices: PointerDevice.TouchScreen }
    }

    DrawerMenu {
        id: menu
        pins: root.prefs.pinnedApps
        inFolder: root.inFolder
        onLaunch: entry => root.launch(entry)
        onPin: item => root.pin(item)
        onExtract: item => root.edit(root.folder, "extract", item.id)
        onDissolve: item => root.edit(item, "dissolve")
        onRename: item => rename.start(item)
        onClosed: if (!rename.visible) input.forceActiveFocus()
    }

    Popup {
        id: rename
        property var folder
        function start(item) {
            folder = item
            nameField.text = item.name
            open()
        }
        anchors.centerIn: parent
        focus: true
        modal: true
        padding: 12
        width: Math.min(root.width - 32, 360)
        background: Rectangle { color: Impulse.base; radius: Impulse.panelRadius; border.color: Impulse.line }
        onOpened: { nameField.forceActiveFocus(); nameField.selectAll() }
        onClosed: input.forceActiveFocus()
        contentItem: TextField {
            id: nameField
            maximumLength: 48
            color: Impulse.ink
            font.family: Appearance.font.family.main
            font.pixelSize: 17
            padding: 12
            selectByMouse: true
            placeholderText: Translation.tr("Folder name")
            selectionColor: Impulse.warm
            selectedTextColor: Impulse.warmInk
            background: Rectangle { radius: Impulse.controlRadius; color: Impulse.surface; border.color: Impulse.warm }
            onAccepted: {
                root.edit(rename.folder, "rename", text)
                rename.close()
            }
        }
    }
}
