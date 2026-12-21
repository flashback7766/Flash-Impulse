pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire

WindowDialog {
    id: root
    property bool isSink: true
    backgroundHeight: 600

    WindowDialogTitle {
        text: root.isSink ? Translation.tr("Audio output") : Translation.tr("Audio input")
    }

    WindowDialogSeparator {
        Layout.topMargin: -22
        Layout.leftMargin: 0
        Layout.rightMargin: 0
    }

    VolumeDialogContent {
        isSink: root.isSink
    }

    RowLayout {
        visible: root.isSink
        Layout.fillWidth: true
        ConfigSwitch {
            buttonIcon: "equalizer"
            text: Translation.tr("Audio effects")
            checked: Config.options.audio.effects.enabled
            onToggled: Config.options.audio.effects.enabled = checked
        }
        DialogButton {
            buttonText: Translation.tr("Equalizer")
            onClicked: {
                root.dismiss()
                GlobalStates.sidebarRightOpen = false
                Quickshell.execDetached(["env", "FLASH_IMPULSE_SETTINGS_PAGE=audio", "qs", "-p", Quickshell.shellPath("settings.qml")])
            }
        }
    }

    WindowDialogButtonRow {
        DialogButton {
            buttonText: Translation.tr("Details")
            onClicked: {
                Quickshell.execDetached(["bash", "-c", `${Config.options.apps.volumeMixer}`]);
                GlobalStates.sidebarRightOpen = false;
            }
        }

        Item {
            Layout.fillWidth: true
        }

        DialogButton {
            buttonText: Translation.tr("Done")
            onClicked: root.dismiss()
        }
    }
}
