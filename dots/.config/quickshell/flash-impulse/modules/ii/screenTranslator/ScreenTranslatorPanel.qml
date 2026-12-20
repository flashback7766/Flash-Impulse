pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

import qs.modules.common
import qs.modules.common.utils
import qs.modules.common.widgets
import qs.services

PanelWindow {
    id: root

    // Interface
    signal dismiss

    // Window props
    visible: false
    // color: Appearance.colors.colLayer0
    color: "black"
    WlrLayershell.namespace: "quickshell:regionSelector"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    // Config
    readonly property string screenshotDir: Directories.screenshotTemp
    readonly property string screenshotPath: `${root.screenshotDir}/image-${screen.name}`

    // Preparation
    property bool screenshotReady: false

    function performTranslation() {
        screenshotReady = true;
    }

    TempScreenshotProcess {
        id: screenshotProc
        running: true
        screen: root.screen
        screenshotDir: root.screenshotDir
        screenshotPath: root.screenshotPath
        onExited: (_, __) => {
            root.visible = true;
            root.performTranslation();
        }
    }

    ZoomViewport {
        id: viewport
        anchors.fill: parent

        ScreencopyView {
            anchors.fill: parent
            live: false
            captureSource: root.screen
        }

        Loader {
            anchors.fill: parent
            active: root.screenshotReady
            sourceComponent: ScreenTextOverlay {
                screenshotPath: root.screenshotPath
            }
        }
    }

    Row {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: -height
        }
        Behavior on anchors.bottomMargin {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }
        Component.onCompleted: {
            anchors.bottomMargin = 8;
        }

        spacing: Impulse.iconGap

        Toolbar {
            id: toolbar
            focus: root.visible
            Keys.onPressed: event => { // Esc to close
                if (event.key === Qt.Key_Escape) {
                    root.dismiss();
                }
            }
            spacing: 0

            IconToolbarButton {
                text: "center_focus_strong"
                enabled: viewport.changed
                Accessible.name: Translation.tr("Reset zoom")
                onClicked: viewport.reset()
                StyledToolTip { text: Translation.tr("Reset zoom") }
            }
            IconToolbarButton {
                id: sleepButton
                onClicked: {
                    toggled = !toggled
                    if (toggled) keyInput.forceActiveFocus()
                }
                text: "key"

                StyledToolTip {
                    z: 9999
                    text: Translation.tr("Key input")
                }
            }

            Revealer {
                reveal: sleepButton.toggled
                Layout.fillHeight: true

                RowLayout {
                    anchors.left: parent.left
                    spacing: Impulse.iconGap
                    Item {} // extra padding
                    ToolbarTextField {
                        id: keyInput
                        implicitWidth: Math.min(400, Math.max(100, root.width - 240))
                        placeholderText: Translation.tr("Paste service account key JSON here")
                        inputMethodHints: Qt.ImhSensitiveData
                        onAccepted: submit()

                        function submit() {
                            const success = GoogleCloud.setKeyJson(text);
                            if (!success) {
                                invalidJsonAnimation.restart();
                            } else {
                                text = "";
                                sleepButton.toggled = false;
                            }
                        }

                        ErrorShakeAnimation {
                            id: invalidJsonAnimation
                            target: keyInput
                        }
                    }
                    IconToolbarButton {
                        id: submitButton
                        onClicked: keyInput.submit()
                        text: "check"
                        toggled: keyInput.text.length > 0

                        StyledToolTip {
                            z: 9999
                            text: Translation.tr("Confirm")
                        }
                    }
                }
            }
        }

        ToolbarPairedFab {
            iconText: "close"
            onClicked: root.dismiss()
            StyledToolTip {
                text: Translation.tr("Close")
            }
        }
    }
}
