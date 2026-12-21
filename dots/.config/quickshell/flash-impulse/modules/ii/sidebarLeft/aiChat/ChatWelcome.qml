pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root
    signal picked(string text)
    signal providersRequested()
    signal shortcutsRequested()
    property bool composing: false
    visible: height >= 100
    clip: true

    ColumnLayout {
        width: Math.min(430, parent.width - 2 * Impulse.gap)
        anchors.centerIn: parent
        spacing: Impulse.sectionGap

        // One short pulse on entry. No timer or animation runs at rest.
        Row {
            id: pulse
            visible: root.height > 370
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 52
            spacing: 4
            Repeater {
                model: [5, 8, 13, 8, 17, 29, 13, 22, 46, 32, 17, 29, 9, 15, 10, 6, 4]
                Rectangle {
                    id: stroke
                    required property int modelData
                    required property int index
                    property real phase: 0
                    width: 4
                    height: 4 + (modelData - 4) * (Impulse.motion ? phase : 1)
                    radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: Impulse.accent
                    opacity: 1 - Math.abs(index - 8) * 0.085
                    SequentialAnimation {
                        running: pulse.visible && Impulse.motion
                        PauseAnimation { duration: Impulse.ms(Math.abs(stroke.index - 8) * 18) }
                        ImpulseMove { target: stroke; property: "phase"; to: 1; time: 345 }
                    }
                }
            }
        }
        ImpulseText {
            Layout.fillWidth: true
            Layout.maximumHeight: Math.min(root.height, 104)
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: root.width < 390 ? 22 : 26
            weight: 680
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            text: Ai.promptProfileInfo.greeting ?? Translation.tr("How can I help?")
        }
        ChatAction {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: parent.width
            visible: Ai.needsSetup
            primary: true
            label: Translation.tr("Connect a provider")
            symbol: "add"
            onClicked: root.providersRequested()
        }
        Loader {
            Layout.fillWidth: true
            Layout.topMargin: Impulse.gap
            active: !root.composing && root.height >= (Ai.needsSetup ? 395 : 290)
            visible: active
            sourceComponent: SuggestionCards {
                limit: root.height < (Ai.needsSetup ? 505 : 440) ? 2 : root.height < (Ai.needsSetup ? 600 : 530) ? 3 : 4
                onPicked: prompt => root.picked(prompt)
            }
        }
        ImpulseButton {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: parent.width
            implicitHeight: Impulse.rowHeight
            implicitWidth: hint.implicitWidth + 2 * Impulse.cardInset
            visible: root.height > 215
            Accessible.name: Translation.tr("Keyboard shortcuts")
            onClicked: root.shortcutsRequested()
            contentItem: ImpulseText {
                id: hint
                text: Translation.tr("Ctrl+K for history · / for commands")
                font.pixelSize: 12
                color: Impulse.muted
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
