pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.common.panels.lock
import qs.modules.ii.bar as Bar

MouseArea {
    id: root
    required property LockContext context
    property bool ambient: false
    property bool showDock: true
    signal pointerHere()
    // Fade in only the newly selected dock. Keep the focused password
    // editor alive on each Wayland surface so no key is lost on crossing.
    property real arrival: showDock ? 1 : 0
    Behavior on arrival {
        enabled: root.showDock
        ImpulseMove { time: 175 }
    }
    onShowDockChanged: {
        if (showDock && !busy && passwordBox) passwordBox.forceActiveFocus()
        if (!showDock) {
            armed = unlock
            disarm.stop()
        }
    }
    property real dim: 0
    property rect clockBox: Qt.rect(0, 0, 0, 0)
    signal activity()
    signal restRequested()
    signal wallpaperPressed(point at)
    // Track on the input surface. A handler behind its MouseArea cannot
    // see these events, and a second grab would interfere with the form.
    readonly property point aim: touch.active ? touch.point.position
        : motion.hovered ? motion.point.position : Qt.point(width / 2, height / 2)
    PointHandler {
        id: touch
        target: null
        acceptedDevices: PointerDevice.TouchScreen
        enabled: root.enabled
        onActiveChanged: if (active) root.pointerHere()
    }
    readonly property bool requirePasswordToPower: Config.options.lock.security.requirePasswordToPower
    readonly property bool busy: context.unlockInProgress
    readonly property bool failed: GlobalStates.screenUnlockFailed
    readonly property int unlock: LockContext.ActionEnum.Unlock
    // A password-free confirmation must never change the PAM target.
    property int armed: unlock
    readonly property int pending: requirePasswordToPower ? context.targetAction : armed
    readonly property string actionName: pending === unlock ? Translation.tr("Unlock")
        : pending === LockContext.ActionEnum.Poweroff ? Translation.tr("Shutdown") : Translation.tr("Reboot")

    function cancel() {
        if (busy) return;
        armed = unlock;
        context.resetTargetAction();
        passwordBox.forceActiveFocus();
    }

    function power(action) {
        if (busy) return;
        if (requirePasswordToPower) {
            if (pending === action) {
                cancel();
                return;
            }
            context.targetAction = action;
            context.resetClearTimer();
            context.shouldReFocus();
        } else if (armed === action) {
            cancel();
            context.unlocked(action);
        } else {
            armed = action;
            disarm.restart();
        }
    }

    Timer { id: disarm; interval: 4000; onTriggered: root.armed = root.unlock }
    Connections {
        target: root.context
        function onShouldReFocus() { passwordBox.forceActiveFocus() }
        function onCurrentTextChanged() {
            root.armed = root.unlock;
            if (passwordBox.text !== root.context.currentText)
                passwordBox.text = root.context.currentText;
        }
    }
    Component.onCompleted: {
        passwordBox.text = context.currentText;
        passwordBox.forceActiveFocus();
    }
    onBusyChanged: if (!busy) passwordBox.forceActiveFocus()
    onEnabledChanged: if (enabled && !busy) passwordBox.forceActiveFocus()
    onPressed: event => {
        pointerHere()
        if (!ambient) wallpaperPressed(Qt.point(event.x, event.y))
        activity()
        cancel()
    }
    Keys.onEscapePressed: {
        if (busy) return
        if (!ambient && pending === unlock && !context.currentText) restRequested()
        else {
            activity()
            cancel()
            context.clearText()
        }
    }
    onAmbientChanged: {
        if (ambient) {
            armed = unlock
            disarm.stop()
        }
        if (!busy) passwordBox.forceActiveFocus()
    }

    // A new pointer enter or a cursor shape update alone is not activity.
    // In particular it must not immediately cancel a direct lock into AOD.
    HoverHandler {
        id: motion
        blocking: false
        property point last: Qt.point(-1, -1)
        onHoveredChanged: {
            if (hovered) root.pointerHere()
            last = point.position
        }
        onPointChanged: {
            const pos = point.position
            if (!hovered || last.x < 0 || Math.hypot(pos.x - last.x, pos.y - last.y) >= 7) {
                if (hovered && last.x >= 0) {
                    if (!root.showDock) root.pointerHere()
                    root.activity()
                }
                last = pos
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        z: 2
        visible: root.ambient || !root.showDock
        cursorShape: root.ambient ? Qt.BlankCursor : Qt.ArrowCursor
        acceptedButtons: Qt.AllButtons
        onPressed: { root.pointerHere(); root.activity() }
        onWheel: { root.pointerHere(); root.activity() }
    }

    Rectangle {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        readonly property real margin: Math.round(Math.min(92, parent.height * 0.075))
        readonly property real dockY: parent.height - height - margin
        // Move the controls around a bottom-anchored clock. Leave the clock
        // in the exact same place, even with a vertical or bottom bar.
        readonly property real gap: Impulse.panelInset
        readonly property real above: root.clockBox.y - height - gap
        readonly property real below: root.clockBox.y + root.clockBox.height + gap
        readonly property bool overlaps: root.clockBox.x < x + width + gap
            && root.clockBox.x + root.clockBox.width > x - gap && dockY > above && dockY < below
        y: {
            if (!overlaps) return Math.max(8, dockY)
            if (below + height + gap <= parent.height) return below
            if (above >= gap) return above
            return Math.max(8, above + height > parent.height - below ? gap : parent.height - height - gap)
        }
        width: Math.min(430, parent.width - 28)
        height: contents.implicitHeight + 24
        color: Impulse.base
        border.color: Impulse.line
        radius: Impulse.panelRadius
        opacity: root.showDock ? root.arrival * (1 - Impulse.phase(root.dim, 0, 0.78)) : 0
        scale: 0.965 + 0.035 * opacity
        transform: Translate { y: 22 * (1 - dock.opacity) }

        ColumnLayout {
            id: contents
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: Impulse.cardInset }
            spacing: Impulse.gap
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.preferredHeight: 30
                spacing: Impulse.gap
                MaterialSymbol { text: "account_circle"; iconSize: 21; color: Impulse.accent }
                ImpulseText { Layout.fillWidth: true; text: SystemInfo.username; weight: 650 }
                MaterialSymbol { visible: !!HyprlandXkb.currentLayoutCode; text: "keyboard_alt"; iconSize: 19; color: Impulse.muted }
                ImpulseText { text: HyprlandXkb.currentLayoutCode; color: Impulse.muted }
                Bar.SysTray {
                    showSeparator: false
                    showOverflowMenu: false
                    pinnedItems: SystemTray.items.values.filter(i => i.id === "Fcitx")
                    visible: pinnedItems.length > 0
                }
                MaterialSymbol {
                    visible: Battery.available
                    text: Battery.isCharging ? "bolt" : "battery_android_full"
                    iconSize: 19
                    color: Battery.isLow && !Battery.isCharging ? Impulse.accent : Impulse.muted
                }
                ImpulseText { visible: Battery.available; text: Math.round(Battery.percentage * 100) + "%"; color: Impulse.muted }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.gap
                ToolbarTextField {
                    id: passwordBox
                    readonly property bool shapes: Config.options.lock.materialShapeChars
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 46
                    readOnly: root.busy
                    echoMode: TextInput.Password
                    passwordMaskDelay: 0
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhHiddenText | Qt.ImhNoPredictiveText
                    placeholderText: root.failed ? Translation.tr("Incorrect password") : Translation.tr("Enter password")
                    placeholderTextColor: root.failed ? Impulse.accent : Impulse.muted
                    color: shapes ? "transparent" : Impulse.ink
                    selectionColor: Impulse.warm
                    selectedTextColor: shapes ? "transparent" : Impulse.warmInk
                    font.pixelSize: 15
                    font.letterSpacing: length ? (shapes ? 7 : 2) : 0
                    horizontalAlignment: TextInput.AlignLeft
                    clip: true
                    background: Rectangle {
                        color: Impulse.surface
                        radius: Impulse.controlRadius
                        border.color: root.failed ? Appearance.colors.colError : passwordBox.activeFocus ? Impulse.accent : Impulse.line
                        Behavior on border.color { ColorAnimation { duration: Impulse.ms(150) } }
                    }
                    cursorDelegate: Rectangle {
                        width: 2
                        color: Impulse.accent
                        opacity: passwordBox.length && !root.busy ? 1 : 0
                    }
                    onTextChanged: if (root.context.currentText !== text) {
                        if (text.length) root.activity()
                        root.context.currentText = text
                    }
                    Keys.onPressed: event => {
                        if (root.busy) return
                        const waking = root.ambient
                        root.activity()
                        // Keep the first printable password character. A wake
                        // key alone must never submit an empty PAM attempt.
                        if (waking && (!event.text || event.key === Qt.Key_Return
                                || event.key === Qt.Key_Enter || event.key === Qt.Key_Space
                                || event.key === Qt.Key_Escape || event.key === Qt.Key_Tab)) {
                            event.accepted = true
                            return
                        }
                        root.context.resetClearTimer();
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            event.accepted = true;
                            if (!event.isAutoRepeat)
                                root.context.tryUnlock(Boolean(event.modifiers & Qt.ControlModifier));
                        }
                    }
                    onAccepted: if (!root.busy) root.context.tryUnlock()
                    Loader {
                        active: passwordBox.shapes && passwordBox.length > 0
                        anchors { fill: parent; leftMargin: passwordBox.leftPadding; rightMargin: passwordBox.rightPadding }
                        sourceComponent: PasswordChars { field: passwordBox }
                    }
                }
                LockDockButton {
                    enabled: !root.busy
                    label: root.requirePasswordToPower ? root.actionName : Translation.tr("Unlock")
                    symbol: root.busy ? "hourglass_top" : root.context.targetAction === root.unlock ? "arrow_forward" : "check"
                    toggled: true
                    onClicked: root.context.tryUnlock()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.tightGap
                MaterialSymbol {
                    Layout.leftMargin: 6
                    visible: root.context.fingerprintsConfigured && root.pending === root.unlock
                    text: "fingerprint"
                    iconSize: 22
                    color: Impulse.muted
                }
                ImpulseText {
                    Layout.leftMargin: 6
                    Layout.fillWidth: true
                    font.pixelSize: 13
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                    color: Impulse.muted
                    text: root.busy ? Translation.tr("Checking…") : root.pending === root.unlock ? ""
                        : root.actionName + " · " + (root.requirePasswordToPower ? Translation.tr("Confirm with password") : Translation.tr("Tap again to confirm"))
                }
                LockDockButton {
                    enabled: !root.busy
                    symbol: "close"
                    visible: root.pending !== root.unlock
                    label: Translation.tr("Cancel")
                    onClicked: root.cancel()
                }
                LockDockButton {
                    enabled: !root.busy
                    visible: root.pending === root.unlock && !root.context.currentText && dock.width >= 350
                    symbol: "aod"
                    label: Translation.tr("Always-on display")
                    onClicked: root.restRequested()
                }
                LockDockButton {
                    enabled: !root.busy
                    visible: root.pending === root.unlock
                    symbol: "dark_mode"
                    label: Translation.tr("Sleep")
                    onClicked: Session.suspend()
                }
                LockDockButton {
                    enabled: !root.busy
                    symbol: "restart_alt"
                    label: Translation.tr("Reboot")
                    toggled: root.pending === LockContext.ActionEnum.Reboot
                    onClicked: root.power(LockContext.ActionEnum.Reboot)
                }
                LockDockButton {
                    enabled: !root.busy
                    symbol: "power_settings_new"
                    label: Translation.tr("Shutdown")
                    toggled: root.pending === LockContext.ActionEnum.Poweroff
                    onClicked: root.power(LockContext.ActionEnum.Poweroff)
                }
            }
        }
    }
}
