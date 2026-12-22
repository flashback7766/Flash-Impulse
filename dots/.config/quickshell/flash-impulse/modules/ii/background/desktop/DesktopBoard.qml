pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import "layout.js" as Layout
import "styles.js" as Styles

Item {
    id: board
    required property string output
    required property bool fullscreen
    required property Item wallpaperItem
    readonly property bool editing: GlobalStates.desktopEditor === output && !GlobalStates.screenLocked
    readonly property var saved: DesktopLayouts.current(output)
    property bool sharing: false
    property var pendingShared: null
    property var pendingPersonal: null
    Component.onCompleted: DesktopLayouts.attach(board)
    Component.onDestruction: {
        DesktopLayouts.detach(board)
        if (editing) GlobalStates.desktopEditor = ""
    }
    onOutputChanged: if (area && area.width > 0) {
        DesktopLayouts.detach(board)
        DesktopLayouts.attach(board)
    }
    readonly property var catalog: ({
        clock: Layout.clockSpec(Translation.tr("Clock")),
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
    property int blur: 60
    property var styles: ({})
    property string selected: ""
    property string raised: ""
    readonly property int usableWidth: area.width
    readonly property int usableHeight: area.height
    readonly property var selectedBox: selected && draft[selected]
        ? Layout.geometry(draft[selected], catalog[selected], area.width, area.height) : null
    readonly property int defaultOpacity: editing ? backdrop : Layout.percent(saved?.backdrop, 90)
    readonly property int defaultBlur: editing ? blur : Layout.percent(saved?.blur, 60)
    readonly property var activeStyles: editing ? styles : Styles.restoreStyles(saved?.styles, catalog)
    readonly property bool canBlur: !!wallpaperItem && !fullscreen && visible
        && GraphicsInfo.api !== GraphicsInfo.Software && !(GameMode.active && Config.options.gameMode.disableBlur)
    readonly property var activeItems: editing ? draft : saved ? Layout.project(saved, catalog, usableWidth, usableHeight) : preset(1)
    readonly property bool legacyClock: Config.options.background.widgets.clock.enable && !Config.options.background.widgets.clock.showOnlyWhenLocked
    readonly property bool legacyWeather: Config.options.background.widgets.weather.enable
    function rectsOverlap(a, b) {
        return !!a && !!b && a.x < b.x + b.w && b.x < a.x + a.w
            && a.y < b.y + b.h && b.y < a.y + a.h
    }
    function overlapsWidget(rect, skipIndex) {
        if (!rect) return false
        for (let i = 0; i < slots.count; i++) {
            if (i === skipIndex) continue
            const other = slots.itemAt(i)
            const otherBox = other?.active ? other.item?.box : null
            if (otherBox && rectsOverlap(rect, otherBox)) return true
        }
        return false
    }
    readonly property var clockBox: {
        if (!visible || editing || fullscreen || GlobalStates.desktopSuspended || legacyClock || slots.count === 0) return null
        const clockSlot = slots.itemAt(0)
        const box = clockSlot?.active ? clockSlot.item?.box : null
        if (!box || overlapsWidget(box, 0)) return null
        return { x: box.x, y: box.y, w: box.w, h: box.h, date: !!clockSlot.item?.hasDate }
    }

    Connections {
        target: GlobalStates
        function onCollectLockLayout(parts) {
            if (!board.visible || board.fullscreen || board.editing) return
            for (let i = 0; i < slots.count; ++i) {
                const slot = slots.itemAt(i)
                const box = slot?.item?.box
                if (!box || slot.modelData === "clock" || !DesktopClocks.uncovered(board.output, box)) continue
                const key = slot.modelData
                const safe = ["resources", "battery", "calendar"].includes(key)
                const style = slot.settings
                parts.push({output: board.output, box, kind: safe ? key : "card",
                    settings: safe ? style : null, radius: style.radius,
                    fill: style.background || Impulse.base, alpha: board.opacityFor(key),
                    blur: board.canBlur ? board.blurFor(key) : 0})
            }
        }
    }

    function opacityFor(key) {
        return Math.max(catalog[key]?.minOpacity ?? 0, activeStyles[key]?.opacity ?? defaultOpacity)
    }
    function blurFor(key) {
        return activeStyles[key]?.blur ?? defaultBlur
    }
    function customize(key) {
        selected = key
        raised = key
        toolbar.item.expanded = true
    }
    function setAppearance(field, value) {
        if (selected) styles = Styles.setStyle(styles, selected, field, value)
        else if (field === "opacity") backdrop = value
        else blur = value
    }
    function place(key, x, y, w, h) {
        draft = Object.assign({}, draft, {
            [key]: Layout.store(x, y, w, h, area.width, area.height)
        })
        raised = key
    }
    function resetStyle() {
        const next = Object.assign({}, styles)
        delete next[selected]
        styles = next
    }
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
            if (selected === key) selected = ""
            const updated = Object.assign({}, draft)
            delete updated[key]
            draft = updated
        } else {
            draft = Layout.insert(draft, key, catalog, area.width, area.height)
            raised = key
        }
    }
    function snapshot() {
        return {output, items: activeItems, snap: editing ? snap : (saved?.snap ?? true),
            backdrop: defaultOpacity, blur: defaultBlur, styles: activeStyles,
            areaWidth: usableWidth, areaHeight: usableHeight}
    }
    function loadProfile(profile) {
        selected = ""
        raised = ""
        draft = profile ? Layout.project(profile, catalog, usableWidth, usableHeight) : preset(1)
        snap = profile?.snap ?? true
        backdrop = Layout.percent(profile?.backdrop, 90)
        blur = Layout.percent(profile?.blur, 60)
        styles = Styles.restoreStyles(profile?.styles, catalog)
    }
    function switchSharing() {
        if (!editing) return
        if (sharing) {
            pendingShared = snapshot()
            loadProfile(pendingPersonal ?? DesktopLayouts.personal(output))
        } else {
            pendingPersonal = snapshot()
            if (pendingShared) loadProfile(pendingShared)
        }
        sharing = !sharing
    }
    function copyFrom(name) {
        const profile = DesktopLayouts.source(name)
        if (editing && profile) loadProfile(profile)
    }
    function finish(save) {
        if (!editing) return
        if (save && usableWidth > 0 && usableHeight > 0)
            DesktopLayouts.commit(snapshot(), sharing, catalog)
        GlobalStates.desktopEditor = ""
    }
    onEditingChanged: {
        pendingPersonal = null
        pendingShared = null
        if (editing) {
            toolsAbove = false
            sharing = DesktopLayouts.synced
            loadProfile(saved)
            forceActiveFocus()
        }
        selected = ""
        raised = ""
    }
    signal wallpaperPressed(point at)
    Keys.onEscapePressed: finish(false)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | Qt.LeftButton
        onClicked: event => {
            if (event.button === Qt.RightButton) GlobalStates.desktopEditor = board.output
            else {
                board.forceActiveFocus()
                board.wallpaperPressed(Qt.point(event.x, event.y))
            }
        }
        onPressAndHold: GlobalStates.desktopEditor = board.output
    }
    DeskArea {
        id: area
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
            id: slots
            model: Object.keys(board.catalog)
            delegate: Loader {
                id: slot
                required property string modelData
                readonly property var spec: board.catalog[modelData]
                readonly property var placement: board.activeItems[modelData]
                readonly property var settings: Styles.resolve(modelData, board.activeStyles[modelData])
                readonly property bool legacy: (modelData === "clock" && board.legacyClock) || (modelData === "weather" && board.legacyWeather)
                active: !!placement && !legacy && (modelData !== "fastfetch" || !board.fullscreen) && board.visible
                    && (modelData === "clock" || !GlobalStates.desktopSuspended)
                anchors.fill: parent
                z: item?.moving ? 3 : board.raised === modelData ? 2 : 1
                sourceComponent: Item {
                    readonly property bool moving: frame._gesturing
                    readonly property var box: frame.visible && body.item && frame.width > 0 && frame.height > 0
                        ? ({ x: area.x + frame.x, y: area.y + frame.y, w: frame.width, h: frame.height }) : null
                    readonly property bool hasDate: slot.modelData === "clock" && slot.settings.dateMode !== 2 && !!body.item?.dateLabel
                    DesktopFrame {
                        id: frame
                        // The clock already occupies its exact final position on
                        // the lock surface. Preserve its pixels across handoff.
                        readonly property real delay: Math.min(0.22, 0.06 + 0.16 * (y + height / 2) / Math.max(1, area.height))
                        readonly property real reveal: slot.modelData === "clock" || board.editing ? 1
                            : Impulse.phase(GlobalStates.desktopReveal, delay, delay + 0.78)
                        opacity: reveal
                        enabled: reveal > 0.3
                        layer.enabled: reveal > 0 && reveal < 1
                        transform: Translate { y: 18 * Math.pow(1 - frame.reveal, 2) }
                        entry: Layout.geometry(slot.placement ?? slot.spec, slot.spec, area.width, area.height)
                        minW: slot.spec.minW
                        minH: slot.spec.minH
                        editing: board.editing
                        snap: board.snap
                        selected: board.selected === slot.modelData
                        label: slot.spec.title
                        visible: editing || slot.modelData !== "player" || slot.settings.keepIdle || (body.item?.available ?? false)
                        onPlaced: (px, py, pw, ph) => board.place(slot.modelData, px, py, pw, ph)
                        onCustomizeRequested: board.customize(slot.modelData)
                        onRemoveRequested: board.toggle(slot.modelData)
                        Loader {
                            id: effect
                            anchors.fill: parent
                            readonly property int amount: board.blurFor(slot.modelData)
                            active: frame.visible && board.canBlur && amount > 0 && tint.color.a < 1
                            sourceComponent: WidgetBackdrop {
                                wallpaper: board.wallpaperItem
                                strength: effect.amount
                                cornerRadius: tint.radius
                                // Area and frame offsets also change during drag and reflow.
                                origin: Qt.point(area.x + frame.x, area.y + frame.y)
                            }
                        }
                        Rectangle {
                            id: tint
                            anchors.fill: parent
                            radius: Math.min(slot.settings.radius, width / 2, height / 2)
                            color: Qt.alpha(slot.settings.background || Impulse.base, board.opacityFor(slot.modelData) / 100)
                            Behavior on color {
                                enabled: !board.editing
                                ColorAnimation { duration: Impulse.ms(145) }
                            }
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
                                const properties = {
                                    editing: Qt.binding(() => board.editing),
                                    settings: Qt.binding(() => slot.settings)
                                }
                                if (slot.modelData === "resources")
                                    properties.cardOpacity = Qt.binding(() => board.opacityFor("resources"))
                                if (slot.modelData === "clock")
                                    properties.tickSeconds = Qt.binding(() => !GlobalStates.desktopSuspended)
                                if (slot.modelData === "terminal") {
                                    properties.output = board.output
                                    properties.committed = Qt.binding(() => !!board.saved?.items?.terminal)
                                }
                                setSource(Qt.resolvedUrl(slot.spec.file + ".qml"), properties)
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: slot.modelData === "clock" && !!body.item && !board.editing
                            sourceComponent: DesktopClockAction {
                                output: board.output
                                radius: tint.radius
                            }
                        }
                    }
                }
            }
        }
        Loader {
            id: toolbar
            anchors.horizontalCenter: parent.horizontalCenter
            // One positional binding avoids a transient top+bottom stretch.
            y: board.toolsAbove ? 0 : parent.height - height
            height: item?.implicitHeight ?? 0
            z: 5
            active: board.editing
            sourceComponent: DesktopTools { target: board; availableHeight: area.height }
        }
    }
}
