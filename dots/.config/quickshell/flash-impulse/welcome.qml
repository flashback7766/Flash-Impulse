//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QSG_USE_SIMPLE_ANIMATION_DRIVER=1
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Adjust this to make the app smaller or larger
//@ pragma Env QT_SCALE_FACTOR=1

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

/**
 * First run.
 *
 * A linear wizard rather than the one long scroll this used to be. The old
 * version put language, bar layout, theme, policies and a pile of links on a
 * single page, which asks a first-time user to decide everything at once and
 * gives no signal about how much is left. One decision per screen, with the
 * step count visible, is the whole difference.
 */
ApplicationWindow {
    id: root
    objectName: "flashImpulseWelcome"
    property string firstRunFilePath: FileUtils.trimFileProtocol(`${Directories.state}/user/first_run.txt`)
    property string firstRunFileContent: "This file is just here to confirm you've been greeted :>"
    property real contentPadding: Impulse.gap
    property bool showNextTime: false

    readonly property var steps: [
        {
            name: Translation.tr("Welcome"),
            icon: "waving_hand",
            component: "modules/welcome/StepWelcome.qml"
        },
        {
            name: Translation.tr("Language"),
            icon: "language",
            component: "modules/welcome/StepLanguage.qml"
        },
        {
            name: Translation.tr("Look"),
            icon: "format_paint",
            component: "modules/welcome/StepLook.qml"
        },
        {
            name: Translation.tr("Layout"),
            icon: "dashboard",
            component: "modules/welcome/StepLayout.qml"
        },
        {
            name: Translation.tr("Performance"),
            icon: "speed",
            component: "modules/welcome/StepPerformance.qml"
        },
        {
            name: Translation.tr("Privacy"),
            icon: "shield_person",
            component: "modules/welcome/StepPrivacy.qml"
        },
        {
            name: Translation.tr("All set"),
            icon: "check_circle",
            component: "modules/welcome/StepDone.qml"
        }
    ]

    property int currentStep: 0
    readonly property bool onFirstStep: root.currentStep === 0
    readonly property bool onLastStep: root.currentStep === root.steps.length - 1

    function goTo(index: int): void {
        const clamped = Math.max(0, Math.min(root.steps.length - 1, index));
        if (clamped === root.currentStep)
            return;
        root.currentStep = clamped;
    }

    visible: true
    onClosing: {
        Quickshell.execDetached(["notify-send", Translation.tr("Welcome"), Translation.tr("You can reopen this any time with <tt>Super+Shift+Alt+/</tt>. Settings live under <tt>Super+I</tt>."), "-a", "Shell"]);
        Qt.quit();
    }
    title: Translation.tr("Flash-Impulse — first run")

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme();
        Config.readWriteDelay = 0; // Welcome app always only sets one var at a time so delay isn't needed
    }

    minimumWidth: 700
    minimumHeight: 560
    width: 940
    height: 720
    color: Impulse.base

    component FooterButton: ImpulseButton {
        id: footerButton
        property string symbol
        property string label
        property bool primary: false
        implicitHeight: Impulse.touchHeight
        implicitWidth: footerContent.implicitWidth + Impulse.panelInset * 2
        buttonRadius: Impulse.controlRadius
        colBackground: footerButton.primary ? Impulse.warm : "transparent"
        colBackgroundHover: footerButton.primary ? Qt.lighter(Impulse.warm, 1.07) : Impulse.field
        colRipple: footerButton.primary ? Impulse.accent : Impulse.line
        Accessible.name: label
        RowLayout {
            id: footerContent
            anchors.centerIn: parent
            spacing: Impulse.gap
            MaterialSymbol {
                text: footerButton.symbol
                iconSize: 18
                color: footerButton.primary ? Impulse.warmInk : Impulse.ink
            }
            ImpulseText {
                text: footerButton.label
                font.pixelSize: 14
                weight: 600
                color: footerButton.primary ? Impulse.warmInk : Impulse.ink
            }
        }
    }

    Shortcut {
        sequences: ["Alt+Right"]
        onActivated: root.goTo(root.currentStep + 1)
    }
    Shortcut {
        sequences: ["Alt+Left"]
        onActivated: root.goTo(root.currentStep - 1)
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: root.contentPadding
        }
        spacing: root.contentPadding

        Item { // Titlebar
            visible: Config.options?.windows.showTitlebar
            Layout.fillWidth: true
            implicitHeight: Math.max(welcomeText.implicitHeight, windowControlsRow.implicitHeight)

            ImpulseText {
                id: welcomeText
                anchors {
                    left: Config.options.windows.centerTitle ? undefined : parent.left
                    horizontalCenter: Config.options.windows.centerTitle ? parent.horizontalCenter : undefined
                    verticalCenter: parent.verticalCenter
                    leftMargin: 12
                }
                color: Impulse.ink
                text: Translation.tr("Setting up")
                font {
                    family: Appearance.font.family.title
                    pixelSize: Appearance.font.pixelSize.title
                    variableAxes: Appearance.font.variableAxes.title
                }
            }
            RowLayout { // Window controls row
                id: windowControlsRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                spacing: Impulse.gap

                ImpulseText {
                    font.pixelSize: 12
                    color: Impulse.muted
                    text: Translation.tr("Show next time")
                }
                ImpulseButton {
                    id: showNextTimeSwitch
                    implicitWidth: Impulse.touchHeight
                    implicitHeight: Impulse.controlHeight
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: root.showNextTime
                    Accessible.name: Translation.tr("Show next time")
                    onClicked: {
                        root.showNextTime = !root.showNextTime;
                        if (root.showNextTime) {
                            Quickshell.execDetached(["rm", root.firstRunFilePath]);
                        } else {
                            Quickshell.execDetached(["bash", "-c", `echo '${StringUtils.shellSingleQuoteEscape(root.firstRunFileContent)}' > '${StringUtils.shellSingleQuoteEscape(root.firstRunFilePath)}'`]);
                        }
                    }
                    ImpulseSwitchIndicator {
                        anchors.centerIn: parent
                        checked: root.showNextTime
                        mirrored: showNextTimeSwitch.mirrored
                        down: showNextTimeSwitch.down
                    }
                }
                ImpulseButton {
                    id: closeButton
                    implicitWidth: Impulse.controlHeight
                    implicitHeight: Impulse.controlHeight
                    buttonRadius: Impulse.controlRadius
                    Accessible.name: Translation.tr("Close")
                    onClicked: root.close()
                    MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: "close"
                        iconSize: 20
                        color: closeButton.hovered ? Impulse.ink : Impulse.muted
                    }

                    StyledToolTip {
                        text: Translation.tr("Tip: Close a window with Super+Q")
                    }
                }
            }
        }

        Rectangle { // Content container
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Impulse.surface
            border.width: 1
            border.color: Impulse.line
            radius: Impulse.panelRadius
            clip: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                ColumnLayout { // Step header
                    Layout.fillWidth: true
                    Layout.leftMargin: Impulse.pageMargin(stepLoader.width)
                    Layout.rightMargin: Impulse.pageMargin(stepLoader.width)
                    Layout.topMargin: Impulse.pageInset
                    spacing: Impulse.groupGap

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Impulse.groupGap

                        MaterialSymbol {
                            text: root.steps[root.currentStep].icon
                            iconSize: 28
                            fill: 1
                            color: Impulse.accent
                        }
                        ImpulseText {
                            Layout.fillWidth: true
                            text: root.steps[root.currentStep].name
                            color: Impulse.ink
                            font {
                                family: Appearance.font.family.title
                                pixelSize: Appearance.font.pixelSize.title
                                variableAxes: Appearance.font.variableAxes.title
                            }
                        }
                        ImpulseText {
                            text: Translation.tr("Step %1 of %2").arg(root.currentStep + 1).arg(root.steps.length)
                            font.pixelSize: 12
                            color: Impulse.muted
                        }
                    }

                    RowLayout {
                        id: stepIndicator
                        Layout.fillWidth: true
                        spacing: Impulse.iconGap

                        Repeater {
                            model: root.steps.length
                            delegate: Rectangle {
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: 4
                                radius: height / 2
                                color: index <= root.currentStep ? Impulse.accent : Impulse.field
                                Behavior on color { ColorAnimation { duration: Impulse.ms(180) } }
                            }
                        }
                    }
                }

                Loader {
                    id: stepLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: Impulse.tightGap
                    active: Config.ready

                    Component.onCompleted: source = root.steps[0].component

                    Connections {
                        target: root
                        function onCurrentStepChanged(): void {
                            switchAnim.complete();
                            switchAnim.start();
                        }
                    }

                    SequentialAnimation {
                        id: switchAnim

                        NumberAnimation {
                            target: stepLoader
                            properties: "opacity"
                            from: 1
                            to: 0
                            duration: Impulse.ms(100)
                            easing.type: Appearance.animation.elementMoveExit.type
                            easing.bezierCurve: Appearance.animationCurves.emphasizedFirstHalf
                        }
                        PropertyAction {
                            target: stepLoader
                            property: "source"
                            value: root.steps[root.currentStep].component
                        }
                        NumberAnimation {
                            target: stepLoader
                            properties: "opacity"
                            from: 0
                            to: 1
                            duration: Impulse.ms(200)
                            easing.type: Appearance.animation.elementMoveEnter.type
                            easing.bezierCurve: Appearance.animationCurves.emphasizedLastHalf
                        }
                    }
                }

                Rectangle { // Footer
                    Layout.fillWidth: true
                    implicitHeight: footerRow.implicitHeight + 28
                    color: Impulse.card

                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top }
                        implicitHeight: 1
                        color: Impulse.line
                    }

                    RowLayout {
                        id: footerRow
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: Impulse.pageMargin(stepLoader.width)
                            rightMargin: Impulse.pageMargin(stepLoader.width)
                        }
                        spacing: Impulse.controlInset

                        FooterButton {
                            // Hidden rather than disabled on the first step: a
                            // greyed-out Back is a control that looks broken.
                            visible: !root.onFirstStep
                            symbol: "arrow_back"
                            label: Translation.tr("Back")
                            onClicked: root.goTo(root.currentStep - 1)
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        FooterButton {
                            visible: !root.onLastStep
                            symbol: "arrow_forward"
                            label: Translation.tr("Next step")
                            primary: true
                            onClicked: root.goTo(root.currentStep + 1)
                        }
                        FooterButton {
                            visible: root.onLastStep
                            symbol: "check"
                            label: Translation.tr("Finish")
                            primary: true
                            onClicked: root.close()
                        }
                    }
                }
            }
        }
    }
}
