pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "layout.js" as Layout

Item {
    id: board
    required property string output
    required property bool fullscreen
    required property Item wallpaperItem
    readonly property bool editing: GlobalStates.desktopEditor === output && !GlobalStates.screenLocked
    readonly property var saved: Persistent.states.desktopLayouts.find(item => item?.output === output)
    readonly property var catalog: ({
        clock: { title: Translation.tr("Clock"), icon: "schedule", file: "DeskClock", minW: 240, minH: 112, w: 330, h: 154, x: 0.025, y: 0.035 },
        weather: { title: Translation.tr("Weather"), icon: "partly_cloudy_day", file: "DeskWeather", minW: 220, minH: 110, w: 262, h: 128, x: 0.98, y: 0.035 },
        player: { title: Translation.tr("Media player"), icon: "music_note", file: "DeskPlayer", minW: 270, minH: 130, w: 350, h: 144, x: 0.025, y: 0.96 },
        calendar: { title: Translation.tr("Calendar"), icon: "calendar_month", file: "DeskCalendar", minW: 260, minH: 230, w: 302, h: 264, x: 0.98, y: 0.96 },
        resources: { title: Translation.tr("Resources"), icon: "monitoring", file: "DeskResources", minW: 230, minH: 144, w: 282, h: 162, x: 0.98, y: 0.36 },
        battery: { title: Translation.tr("Battery"), icon: "battery_charging_full", file: "DeskBattery", minW: 210, minH: 105, w: 244, h: 116, x: 0.025, y: 0.35 },
        notes: { title: Translation.tr("Notes"), icon: "edit_note", file: "DeskNotes", minW: 210, minH: 130, w: 290, h: 182, x: 0.025, y: 0.62 },
        terminal: { title: Translation.tr("Terminal"), icon: "terminal", file: "DeskTerminal", minOpacity: 35, minW: 330, minH: 198, w: 680, h: 396, x: 0.5, y: 0.06 },
        fastfetch: { title: "Fastfetch", icon: "data_object", file: "DeskFastfetch", minW: 318, minH: 196, w: 382, h: 224, x: 0.50, y: 0.035 }
    })
    readonly property var presets: [
        {title: Translation.tr("Minimal"), keys: ["clock"]},
        {title: Translation.tr("Everyday"), keys: ["clock", "player", "calendar"]},
        {title: Translation.tr("Dashboard"), keys: ["clock", "weather", "player", "calendar", "resources", "battery", "notes"]},
        {title: Translation.tr("Empty"), keys: []}
    ]
    readonly property bool acceptsKeyboard: !!activeItems.notes || !!activeItems.terminal
    property var draft: ({})
    property bool snap: true
    property bool toolsAbove: false
    property int backdrop: 90
    property string raised: ""
    readonly property var activeItems: editing ? draft : saved ? Layout.restore(saved.items, catalog) : preset(1)
    readonly property bool legacyClock: Config.options.background.widgets.clock.enable && !Config.options.background.widgets.clock.showOnlyWhenLocked
    readonly property bool legacyWeather: Config.options.background.widgets.weather.enable

    function preset(index) {
        let result = {}
        for (const key of presets[index].keys) {
            if (key === "clock" && legacyClock || key === "weather" && legacyWeather) continue
            result = Layout.insert(result, key, catalog, area.width, area.height)
        }
        return result
    }
    function toggle(key) {
        if (draft[key]) {
            const updated = Object.assign({}, draft)
            delete updated[key]
            draft = updated
        } else {
            draft = Layout.insert(draft, key, catalog, area.width, area.height)
            raised = key
        }
    }
    function finish(save) {
        if (!editing) return
        if (save) {
            const other = Persistent.states.desktopLayouts.filter(item => item?.output !== output)
            Persistent.states.desktopLayouts = other.concat([{output, items: draft, snap, backdrop}])
        }
        GlobalStates.desktopEditor = ""
    }
    onEditingChanged: {
        if (editing) {
            toolsAbove = false
            draft = saved ? Layout.restore(saved.items, catalog) : preset(1)
            snap = saved?.snap ?? true
            backdrop = saved?.backdrop ?? 90
            forceActiveFocus()
        }
        raised = ""
    }
    Keys.onEscapePressed: finish(false)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | Qt.LeftButton
        onClicked: event => {
            if (event.button === Qt.RightButton) GlobalStates.desktopEditor = board.output
            else board.forceActiveFocus()
        }
        onPressAndHold: GlobalStates.desktopEditor = board.output
    }
    Item {
        id: area
        readonly property bool vertical: Config.options.bar.vertical
        readonly property int bar: vertical ? Appearance.sizes.verticalBarWidth : Appearance.sizes.barHeight
        anchors.fill: parent
        anchors.margins: Impulse.panelInset
        anchors.topMargin: Impulse.panelInset + (!vertical && !Config.options.bar.bottom ? bar : 0)
        anchors.bottomMargin: Impulse.panelInset + (!vertical && Config.options.bar.bottom ? bar : 0)
        anchors.leftMargin: Impulse.panelInset + (vertical && !Config.options.bar.bottom ? bar : 0)
        anchors.rightMargin: Impulse.panelInset + (vertical && Config.options.bar.bottom ? bar : 0)
        Loader {
            active: board.editing && board.snap
            anchors.fill: parent
            sourceComponent: Canvas {
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0,0,width,height)
                    ctx.fillStyle = Qt.alpha(Impulse.ink, 0.18)
                    for (let x=0; x<width; x+=16)
                        for (let y=0; y<height; y+=16) ctx.fillRect(x,y,1.5,1.5)
                }
            }
        }
        Repeater {
            model: Object.keys(board.catalog)
            delegate: Loader {
                id: slot
                required property string modelData
                readonly property var spec: board.catalog[modelData]
                readonly property var placement: board.activeItems[modelData]
                readonly property bool legacy: (modelData === "clock" && board.legacyClock) || (modelData === "weather" && board.legacyWeather)
                active: !!placement && !legacy && (modelData !== "fastfetch" || !board.fullscreen) && board.visible && !GlobalStates.screenLocked
                anchors.fill: parent
                z: item?.moving ? 3 : board.raised === modelData ? 2 : 1
                sourceComponent: Item {
                    readonly property bool moving: frame._gesturing
                    DesktopFrame {
                        id: frame
                        entry: Layout.geometry(slot.placement ?? slot.spec, slot.spec, area.width, area.height)
                        minW: slot.spec.minW
                        minH: slot.spec.minH
                        editing: board.editing
                        snap: board.snap
                        label: slot.spec.title
                        visible: editing || slot.modelData !== "player" || (body.item?.available ?? false)
                        onPlaced: (px,py,pw,ph) => {
                            board.draft = Object.assign({}, board.draft, {
                                [slot.modelData]: Layout.store(px,py,pw,ph,area.width,area.height)
                            })
                            board.raised = slot.modelData
                        }
                        onRemoveRequested: board.toggle(slot.modelData)
                        Loader {
                            anchors.fill: parent
                            active: slot.modelData === "terminal" && tint.color.a < 1
                                && !!board.wallpaperItem && !board.fullscreen
                                && GraphicsInfo.api !== GraphicsInfo.Software
                                && !(GameMode.active && Config.options.gameMode.disableBlur)
                            sourceComponent: TerminalBackdrop {
                                wallpaper: board.wallpaperItem
                                // Area and frame offsets also change during drag and reflow.
                                origin: Qt.point(area.x + frame.x, area.y + frame.y)
                            }
                        }
                        Rectangle {
                            id: tint
                            anchors.fill: parent
                            visible: slot.modelData !== "clock"
                            radius: Impulse.cardRadius
                            readonly property int opacityPercent: board.editing ? board.backdrop : (board.saved?.backdrop ?? 90)
                            color: Qt.alpha(Impulse.base, Math.max(slot.spec.minOpacity ?? 0, opacityPercent) / 100)
                            Behavior on color { ColorAnimation { duration: Impulse.ms(145) } }
                        }
                        ImpulseText {
                            anchors.centerIn: parent
                            visible: !body.active
                            text: Translation.tr("Weather after saving")
                            color: Impulse.muted
                        }
                        Loader {
                            id: body
                            active: slot.modelData !== "weather" || !!board.saved?.items?.weather || Config.options.bar.weather.enable
                            anchors.fill: parent
                            Component.onCompleted: {
                                const properties = { editing: Qt.binding(() => board.editing) }
                                if (slot.modelData === "terminal") {
                                    properties.output = board.output
                                    properties.committed = Qt.binding(() => !!board.saved?.items?.terminal)
                                }
                                setSource(Qt.resolvedUrl(slot.spec.file + ".qml"), properties)
                            }
                        }
                    }
                }
            }
        }
        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            // One positional binding avoids a transient top+bottom stretch.
            y: board.toolsAbove ? 0 : parent.height - height
            height: item?.implicitHeight ?? 0
            z: 5
            active: board.editing
            sourceComponent: DesktopTools { target: board }
        }
    }
}
