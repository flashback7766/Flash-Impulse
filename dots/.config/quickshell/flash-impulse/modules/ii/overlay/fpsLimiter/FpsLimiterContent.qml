import qs.services
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.overlay

OverlayBackground {
    id: root

    enum State { Normal, Success, Error }

    property real padding: Impulse.panelInset
    property var currentState: FpsLimiterContent.State.Normal
    implicitWidth: content.implicitWidth + (padding * 2)
    implicitHeight: content.implicitHeight + (padding * 2)

    Timer {
        id: iconResetTimer
        interval: 1000
        onTriggered: {
            root.currentState = FpsLimiterContent.State.Normal;
        }
    }

    function applyLimit() {
        if (fpsSetter.running) return;
        const value = fpsField.text.trim();
        if (!/^[0-9]{1,5}$/.test(value)) {
            currentState = FpsLimiterContent.State.Error;
            iconResetTimer.restart();
            return;
        }
        fpsSetter.exec(["bash", Quickshell.shellPath("scripts/desktop/set-fps-limit.sh"), value]);
    }

    Process {
        id: fpsSetter
        onExited: code => {
            root.currentState = code === 0 ? FpsLimiterContent.State.Success : FpsLimiterContent.State.Error;
            iconResetTimer.restart();
        }
    }

    RowLayout {
        id: content
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14 }
        spacing: Impulse.tightGap

        ToolbarTextField {
            id: fpsField
            Layout.fillWidth: true
            Layout.preferredWidth: 200
            placeholderText: Translation.tr("Set FPS limit")
            readOnly: fpsSetter.running
            Layout.preferredHeight: 44
            onTextEdited: root.currentState = FpsLimiterContent.State.Normal
            colBackground: Impulse.base
            inputMethodHints: Qt.ImhDigitsOnly
            focus: true

            onAccepted: {
                root.applyLimit();
            }
        }

        ImpulseButton {
            id: applyButton
            implicitWidth: 44
            implicitHeight: Impulse.touchHeight
            enabled: !fpsSetter.running && fpsField.text.length > 0
            Accessible.name: Translation.tr("Save")
            toggled: enabled
            onClicked: root.applyLimit()
            contentItem: MaterialSymbol {
                anchors.centerIn: parent
                text: root.currentState === FpsLimiterContent.State.Error ? "error"
                    : root.currentState === FpsLimiterContent.State.Success ? "check" : "save"
                iconSize: 21
                color: root.currentState === FpsLimiterContent.State.Error ? Appearance.colors.colError : Impulse.accent
            }
        }
    }
    ImpulseText {
        anchors { horizontalCenter: parent.horizontalCenter; top: content.bottom; topMargin: 4 }
        font.pixelSize: 12
        color: Impulse.muted
        text: root.currentState === FpsLimiterContent.State.Error
            ? (/^[0-9]{1,5}$/.test(fpsField.text.trim()) ? Translation.tr("Save failed") : Translation.tr("Enter a valid number"))
            : root.currentState === FpsLimiterContent.State.Success ? Translation.tr("Saved") : Translation.tr("0 removes the limit")
    }
}
