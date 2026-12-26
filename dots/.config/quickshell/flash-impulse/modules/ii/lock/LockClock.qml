pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.background.desktop
import qs.modules.ii.background.widgets.clock as Classic
import qs.services
import "../background/desktop/layout.js" as Layout
import "../background/desktop/styles.js" as Styles

DeskArea {
    id: root
    required property string output
    required property real ambient
    required property real locked
    required property bool dark
    required property bool statusVisible
    readonly property var saved: DesktopLayouts.current(output)
    readonly property var catalog: ({ clock: Layout.clockSpec(Translation.tr("Clock")) })
    readonly property var placement: saved ? Layout.project(saved, catalog, width, height).clock : catalog.clock
    readonly property var classic: Config.options.background.widgets.clock
    readonly property bool useClassic: classic.enable && (!classic.showOnlyWhenLocked || !placement)
    readonly property var style: Styles.restoreStyles(saved?.styles, catalog).clock
    readonly property var prefs: Styles.resolve("clock", useClassic ? {
        font: classic.digital.font.family, weight: classic.digital.font.weight,
        dateMode: classic.digital.showDate ? 0 : 4
    } : style)
    readonly property real tint: !useClassic && placement
        ? (style?.opacity ?? Layout.percent(saved?.backdrop, 90)) / 100 : 0
    readonly property var box: {
        if (useClassic) {
            const anchor = !classic.showOnlyWhenLocked && DesktopClocks.classicPositions[output]
            const w = Math.min(width, Math.max(1, classicFace.implicitWidth))
            const h = Math.min(height, Math.max(1, classicFace.implicitHeight))
            const centered = !anchor && Config.options.lock.centerClock
            const left = anchor ? anchor.x - x : centered ? (width - w) / 2 : classic.x - x
            const top = anchor ? anchor.y - y : centered ? (height - h) * 0.10 : classic.y - y
            return {x: Layout.clamp(left, -x, parent.width - w - x),
                y: Layout.clamp(top, -y, parent.height - h - y), w, h}
        }
        return Layout.geometry(placement ?? {
            x: Config.options.lock.centerClock ? 0.5 : 0.025, y: 0.085,
            w: Math.min(445, width), h: Math.min(218, height * 0.3)
        }, catalog.clock, Math.max(1, width), Math.max(1, height))
    }
    readonly property rect bounds: Qt.rect(x + box.x, y + box.y, box.w, box.h)
    readonly property real phase: Impulse.phase(ambient, 0, 1)
    readonly property int minute: DateTime.clock.date.getMinutes()
    // Move on a small 5 x 5 lattice. No frame clock or perpetual animations.
    property real driftX: ((minute * 3) % 5 - 2) * 3
    property real driftY: (Math.floor(minute / 5) % 5 - 2) * 3
    Behavior on driftX { enabled: root.phase === 1; ImpulseMove { time: 900 } }
    Behavior on driftY { enabled: root.phase === 1; ImpulseMove { time: 900 } }
    readonly property bool stacked: useClassic ? classic.styleLocked === "digital" && classic.digital.vertical
        : prefs.arrangement === 1 || !prefs.arrangement && box.h >= box.w * 1.15
    readonly property var rest: Layout.ambientClock(parent.width, parent.height, Battery.available, stacked)
    // Lift the clock clear of the sun as the eclipse opens.
    readonly property real dx: rest.x - x + driftX + rest.w / 2 - box.x - box.w / 2
    readonly property real dy: rest.y - y + driftY + rest.h / 2 - box.y - box.h / 2
    readonly property real lift: Layout.clockLift(dx, dy, parent.height, y + box.y, rest.y + driftY)
    readonly property real cx: box.x + box.w / 2 + dx * phase
    readonly property real cy: box.y + box.h / 2 + dy * phase - lift * phase * (1 - phase)
    readonly property color ink: prefs.ink || (tint >= 0.5 || dark === Impulse.dark
        ? Impulse.ink : dark ? "#f5f4f1" : "#22252b")
    readonly property color accent: prefs.accent || (tint >= 0.5 || dark === Impulse.dark
        ? Impulse.accent : dark ? "#ffa15f" : "#933c06")
    readonly property color glow: !prefs.accent || accent.hslLightness < 0.12 ? "#ffa15f"
        : Qt.hsla(accent.hslHue, accent.hslSaturation, Math.max(0.68, accent.hslLightness), 1)
    readonly property real fit: Math.min(rest.w / Math.max(1, box.w), rest.h / Math.max(1, box.h))

    // Keep the very same glyphs throughout a move whenever the layout fits.
    // Only complex faces (seconds, week strip, side date, etc.) need reflow.
    readonly property bool continuousFace: !useClassic && !Layout.clockSplit(prefs, box.w, box.h)
        && !Layout.clockWeek(prefs, box.w, box.h) && (!prefs.align || prefs.align === 2)
        && !(prefs.timeMode === 3 ? Layout.hasSeconds(prefs.timePattern)
            : prefs.seconds || (!prefs.timeMode && Layout.hasSeconds(Config.options.time.format)))
        && fit * box.h >= rest.h * 0.72 && fit <= 1.7
    readonly property real faceScale: continuousFace ? fit : Math.min(1.2, fit)
    // A light desktop needs the opposite ink as the sky darkens. Preserve
    // the shape of each digit as its fill passes through the sky's luminance.
    property real skyPhase: ambient
    property real skyInk: 0
    readonly property bool invertInk: ink.hslLightness < 0.5
    readonly property real recolor: Math.max(invertInk ? skyInk : 0,
        continuousFace ? Impulse.phase(skyPhase, invertInk ? 0.30 : 0.12, invertInk ? 0.47 : 0.92) : 0)
    readonly property color faceInk: blend(ink, "#dce0ea")
    readonly property real contour: invertInk ? 4 * recolor * (1 - recolor) : 0
    // A replacement dial and its outgoing face always add up to one.
    readonly property real replacement: continuousFace ? 0 : Impulse.phase(skyPhase, 0.29, 0.55)
    readonly property bool onDesktop: useClassic ? !classic.showOnlyWhenLocked : !!placement
    opacity: onDesktop ? 1 : Math.min(1, locked + phase)
    function blend(from: color, to: color): color {
        return Qt.rgba(from.r + (to.r - from.r) * recolor, from.g + (to.g - from.g) * recolor,
            from.b + (to.b - from.b) * recolor, 1)
    }
    Item {
        id: position
        width: root.box.w
        height: root.box.h
        x: root.cx - width / 2
        y: root.cy - height / 2
        scale: 1 + (root.faceScale - 1) * root.phase
        opacity: 1 - root.replacement
        visible: opacity > 0
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(root.prefs.background || Impulse.base, root.tint * (1 - root.phase))
            radius: Math.min(root.prefs.radius, width / 2, height / 2)
        }
        Loader {
            anchors.fill: parent
            active: !root.useClassic && position.visible
            sourceComponent: DeskClock {
                editing: false
                contour: root.contour
                settings: Object.assign({}, root.prefs, {
                    // The scene already drives the color on every frame.
                    animateInk: false, ink: root.faceInk, accent: root.blend(root.accent, root.glow)
                })
            }
        }

        Loader {
            id: classicFace
            anchors.centerIn: parent
            active: root.useClassic
            scale: Math.min(1, root.width / Math.max(1, implicitWidth), root.height / Math.max(1, implicitHeight))
            sourceComponent: Column {
                spacing: Impulse.controlInset
                Loader {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: root.classic.styleLocked === "cookie"
                    sourceComponent: Classic.CookieClock {}
                }
                Loader {
                    anchors.horizontalCenter: parent.horizontalCenter
                    active: root.classic.styleLocked === "cookie" && root.classic.quote.enable && !!root.classic.quote.text
                    sourceComponent: Classic.CookieQuote {}
                }
                Loader {
                    active: root.classic.styleLocked === "digital"
                    sourceComponent: Classic.DigitalClock { colText: root.faceInk }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + Impulse.gap
            spacing: Impulse.iconGap
            visible: opacity > 0
            opacity: root.statusVisible && Config.options.lock.showLockedText
                && root.bounds.y + root.bounds.height + 38 < root.parent.height ? root.locked : 0
            MaterialSymbol { iconSize: 17; color: root.faceInk; text: "lock" }
            ImpulseText { color: root.faceInk; text: Translation.tr("Locked") }
        }
    }

    Loader {
        x: root.cx - width / 2
        y: root.cy - height / 2
        width: root.rest.w
        height: root.rest.h
        scale: 0.88 + 0.12 * root.phase
        opacity: root.replacement
        active: opacity > 0
        sourceComponent: DeskClock {
            editing: false
            minuteOnly: true
            settings: Object.assign({}, root.prefs, {
                ink: "#dce0ea", accent: root.glow, arrangement: root.stacked ? 1 : 2,
                align: 2, week: 2, padding: 75
            })
        }
    }

    Row {
        id: charge
        x: Math.round(root.cx - width / 2)
        y: Math.round(root.cy + (root.continuousFace ? root.box.h * root.fit : root.rest.h) / 2 + 8)
        spacing: Impulse.controlInset
        visible: Battery.available && opacity > 0
        opacity: Impulse.phase(root.ambient, 0.6, 1)
        MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            visible: Battery.isCharging
            iconSize: 18
            color: root.glow
            text: "bolt"
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 12
            radius: 3
            border.width: 1
            border.color: "#afb5c2"
            color: "transparent"
            Rectangle {
                x: 2; y: 2; height: 8
                radius: 1
                width: Math.round(20 * Math.max(0, Math.min(1, Battery.percentage)))
                color: Battery.isLow ? "#ffb1a5" : root.glow
            }
            Rectangle {
                x: 25; y: 4; width: 2; height: 4; radius: 1
                color: "#afb5c2"
            }
        }
        ImpulseText {
            color: "#ced2dc"
            text: Math.round(Battery.percentage * 100) + "%"
            weight: 600
            font.pixelSize: 15
        }
    }
}
