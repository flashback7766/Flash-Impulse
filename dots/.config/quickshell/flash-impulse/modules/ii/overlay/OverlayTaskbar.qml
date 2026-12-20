pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas

Rectangle {
    id: root

    readonly property int padding: Impulse.iconGap
    readonly property bool compact: parent.width < 530
    readonly property int buttonSize: Math.min(44, Math.floor((parent.width - 44) / OverlayContext.availableWidgets.length))
    opacity: OverlayContext.reveal
    enabled: GlobalStates.overlayOpen
    visible: opacity > 0
    transform: Translate { y: -10 * (1 - root.opacity) }
    scale: Config.options.overlay.openingZoomAnimation ? 0.965 + opacity * 0.035 : 1
    implicitWidth: contentRow.implicitWidth + padding * 2
    implicitHeight: contentRow.implicitHeight + padding * 2
    color: Impulse.base
    radius: Impulse.panelRadius
    border.color: Impulse.line

    RowLayout {
        id: contentRow
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: Impulse.iconGap

        Row {
            spacing: Impulse.textGap
            Repeater {
                model: ScriptModel {
                    values: OverlayContext.availableWidgets
                }
                delegate: WidgetButton {
                    required property var modelData
                    identifier: modelData.identifier
                    label: modelData.title
                    materialSymbol: modelData.materialSymbol
                }
            }
        }

        Separator { visible: !root.compact }
        TimeWidget { visible: !root.compact }
        Separator {
            visible: !root.compact && Battery.available
        }
        BatteryWidget {
            visible: !root.compact && Battery.available
        }
    }

    component Separator: Rectangle {
        implicitWidth: 1
        color: Impulse.line
        Layout.fillHeight: true
        Layout.topMargin: 10
        Layout.bottomMargin: 10
    }

    component TimeWidget: StyledText {
        Layout.alignment: Qt.AlignVCenter
        Layout.leftMargin: 8
        Layout.rightMargin: 6

        text: DateTime.time
        color: Impulse.ink
        font {
            family: Appearance.font.family.numbers
            variableAxes: Appearance.font.variableAxes.numbers
            pixelSize: 17
        }
    }
    
    component BatteryWidget: Row {
        id: batteryWidget
        Layout.alignment: Qt.AlignVCenter
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        spacing: Impulse.textGap
        property color colText: Battery.isLowAndNotCharging ? Appearance.colors.colError : Impulse.ink

        MaterialSymbol {
            id: boltIcon
            anchors.verticalCenter: parent.verticalCenter
            fill: 1
            text: Battery.isCharging ? "bolt" : "battery_android_full"
            color: batteryWidget.colText
            iconSize: 21
            animateChange: true
        }
        
        StyledText {
            id: batteryText
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(Battery.percentage * 100) + "%"
            color: batteryWidget.colText
            font {
                family: Appearance.font.family.numbers
                variableAxes: Appearance.font.variableAxes.numbers
                pixelSize: 15
            }
        }
    }

    component WidgetButton: ImpulseButton {
        id: widgetButton
        required property string label
        Accessible.name: label
        required property string identifier
        required property string materialSymbol

        Layout.alignment: Qt.AlignVCenter

        toggled: Persistent.states.overlay.open.includes(identifier)
        holdForMenu: true
        altAction: () => OverlayContext.requestCenter(identifier)
        onClicked: {
            if (widgetButton.toggled) {
                Persistent.states.overlay.open = Persistent.states.overlay.open.filter(type => type !== identifier);
            } else {
                Persistent.states.overlay.open.push(identifier);
            }
        }
        implicitWidth: root.buttonSize
        implicitHeight: Impulse.touchHeight
        padding: 0
        StyledToolTip {
            text: widgetButton.label + (widgetButton.toggled ? "\n" + Translation.tr("Hold to center") : "")
        }
        contentItem: Item {
            MaterialSymbol {
                anchors.centerIn: parent
                iconSize: 22
                text: widgetButton.materialSymbol
                color: widgetButton.toggled || widgetButton.visualFocus ? Impulse.accent : Impulse.muted
                transform: Translate {
                    y: widgetButton.down ? 1 : widgetButton.hovered ? -1 : 0
                    Behavior on y { ImpulseMove { time: 135 } }
                }
            }
            Rectangle {
                anchors { bottom: parent.bottom; bottomMargin: 3; horizontalCenter: parent.horizontalCenter }
                width: widgetButton.toggled ? 12 : 0
                height: 2
                radius: 1
                color: Impulse.accent
                Behavior on width { ImpulseMove { time: 165 } }
            }
        }
    }
}
