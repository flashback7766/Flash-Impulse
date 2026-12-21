pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

ColumnLayout {
    id: root
    required property var client
    required property string appName
    signal invoke(string action, int workspace)
    readonly property int workspace: client?.workspace?.id ?? 0
    property int page: Math.max(0, Math.floor((Math.min(100, workspace) - 1) / 5))
    spacing: 2

    component Control: ImpulseButton {
        id: control
        required property string label
        property string symbol: ""
        property bool destructive: false
        property bool compact: false
        readonly property color tint: destructive ? Impulse.danger : toggled ? Impulse.accent : Impulse.ink
        implicitHeight: Impulse.rowHeight
        implicitWidth: compact ? Impulse.rowHeight : 0
        Layout.fillWidth: true
        focusPolicy: Qt.StrongFocus
        Accessible.name: label
        colBackgroundHover: destructive ? Qt.alpha(Impulse.danger, 0.12) : Impulse.surface
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
        Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
        Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
        Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
        Rectangle {
            anchors.fill: parent
            radius: Impulse.controlRadius
            color: "transparent"
            border.color: Impulse.accent
            opacity: control.visualFocus ? 1 : 0
            Behavior on opacity { ImpulseMove { time: 105 } }
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: control.compact ? 0 : 10
            anchors.rightMargin: anchors.leftMargin
            spacing: Impulse.gap
            MaterialSymbol {
                visible: control.symbol !== ""
                Layout.fillWidth: control.compact
                horizontalAlignment: Text.AlignHCenter
                text: control.symbol
                iconSize: 19
                color: control.compact ? Impulse.muted : control.tint
                animateChange: true
            }
            ImpulseText {
                visible: !control.compact || !control.symbol
                Layout.fillWidth: true
                horizontalAlignment: control.compact ? Text.AlignHCenter : Text.AlignLeft
                text: control.label
                color: control.tint
                weight: control.compact || control.toggled ? 645 : 520
            }
        }
    }

    component Rule: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Impulse.line
    }

    ColumnLayout {
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        Layout.topMargin: 4
        Layout.bottomMargin: 3
        spacing: 2
        ImpulseText {
            Layout.preferredWidth: 272
            Layout.fillWidth: true
            text: root.appName
            weight: 680
            font.pixelSize: 16
        }
        ImpulseText {
            Layout.preferredWidth: 272
            Layout.fillWidth: true
            text: root.client?.title ?? ""
            visible: !!text && text.toLowerCase() !== root.appName.toLowerCase()
            color: Impulse.muted
            font.pixelSize: 13
            weight: 460
        }
    }
    Rule {}
    Control {
        id: maximize
        toggled: root.client?.fullscreen === 1
        symbol: toggled ? "filter_none" : "crop_square"
        label: toggled ? Translation.tr("Restore size") : Translation.tr("Maximize")
        onClicked: root.invoke("maximize", 0)
        Component.onCompleted: forceActiveFocus()
    }
    Control {
        toggled: root.client?.fullscreen === 2
        symbol: toggled ? "fullscreen_exit" : "fullscreen"
        label: toggled ? Translation.tr("Exit fullscreen") : Translation.tr("Fullscreen")
        onClicked: root.invoke("fullscreen", 0)
    }
    Control {
        visible: !root.client?.pinned
        symbol: root.client?.floating ? "view_quilt" : "picture_in_picture_alt"
        label: root.client?.floating ? Translation.tr("Return to tiling") : Translation.tr("Float window")
        onClicked: root.invoke("float", 0)
    }
    Control {
        visible: !!root.client?.floating
        toggled: !!root.client?.pinned
        symbol: toggled ? "keep_off" : "keep"
        label: toggled ? Translation.tr("Unpin window") : Translation.tr("Show on all workspaces")
        onClicked: root.invoke("pin", 0)
    }
    Rule { visible: destinations.visible }
    ImpulseText {
        visible: destinations.visible
        Layout.leftMargin: 10
        Layout.topMargin: 3
        Layout.bottomMargin: 2
        font.pixelSize: 12
        color: Impulse.muted
        weight: 610
        text: Translation.tr("Move to workspace")
    }
    RowLayout {
        id: destinations
        visible: !root.client?.pinned
        spacing: 2
        Control {
            compact: true
            label: Translation.tr("Previous workspaces")
            symbol: "chevron_left"
            enabled: root.page > 0
            onClicked: --root.page
        }
        Repeater {
            model: 5
            delegate: Control {
                required property int index
                readonly property int number: root.page * 5 + index + 1
                compact: true
                label: String(number)
                Accessible.name: Translation.tr("Workspace") + " " + label
                toggled: root.workspace === number
                enabled: !toggled
                opacity: 1
                onClicked: root.invoke("move", number)
            }
        }
        Control {
            compact: true
            label: Translation.tr("Next workspaces")
            symbol: "chevron_right"
            enabled: root.page < 19
            onClicked: ++root.page
        }
    }
    Rule {}
    Control {
        symbol: "close"
        destructive: true
        label: Translation.tr("Close window")
        onClicked: root.invoke("close", 0)
    }
}
