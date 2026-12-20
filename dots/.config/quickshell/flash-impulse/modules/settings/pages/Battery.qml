import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.modules.common.models.quickToggles
import Quickshell.Services.UPower
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

ContentPage {
    id: page
    forceWidth: true

    property string powerConfigPath: FileUtils.trimFileProtocol(`${Directories.config}/flash-impulse/power-config.json`)
    PowerProfilesToggle { id: power }
    readonly property var profileChoices: power.profiles.map(profile => ({
        displayName: Translation.tr(power.labelFor(profile)),
        icon: power.symbolFor(profile),
        value: profile === PowerProfile.PowerSaver ? "power-saver"
            : profile === PowerProfile.Performance ? "performance" : "balanced"
    }))
    property string defaultBatteryProfile: "power-saver"
    property string defaultAcProfile: "performance"
    property bool autoSwitchProfiles: true
    // 101 is the existing on-disk sentinel. Never show it as a percentage.
    readonly property int fullChargeValue: Config.options.battery.full
    readonly property bool fullAlert: fullChargeValue >= 0 && fullChargeValue <= 100
    property int previousFull: 100
    onFullChargeValueChanged: {
        // Keep the last valid threshold even if another window disables it.
        if (fullChargeValue >= 0 && fullChargeValue <= 100) previousFull = fullChargeValue
    }
    property int chargeThreshold: 100
    property bool adaptiveCharging: false
    // Guards the adaptive switch's handler: every programmatic write of
    // adaptiveCharging re-enters it through the checked binding, which used to
    // double-fire the threshold write and, on page load, force the limit to
    // the loaded mode before the user had touched anything.
    property bool adaptiveGuard: false

    /** The one path every writer of the adaptive switch takes. */
    function setAdaptive(on: bool) {
        adaptiveGuard = true;
        adaptiveCharging = on;
        const limit = on ? 80 : 100
        if (chargeThreshold !== limit) setChargeLimit(limit)
        savePowerConfig();
        adaptiveGuard = false;
    }

    function loadPowerConfig() {
        queryThresholdProc.running = true;
    }

    Component.onCompleted: {
        if (page.fullAlert) page.previousFull = page.fullChargeValue
        page.loadPowerConfig();
    }

    function setChargeLimit(limit) {
        page.chargeThreshold = limit;
        Quickshell.execDetached(["/usr/local/bin/thinkpad-charge-threshold.sh", "set", limit.toString()]);
    }

    function savePowerConfig() {
        const data = {
            profiles: {
                ac: page.defaultAcProfile,
                battery: page.defaultBatteryProfile,
                autoSwitch: page.autoSwitchProfiles
            },
            battery: {
                chargeThreshold: page.chargeThreshold,
                adaptive: page.adaptiveCharging
            }
        };
        powerConfigFile.setText(JSON.stringify(data, null, 2) + "\n")
    }

    Process {
        id: queryThresholdProc
        command: ["/usr/local/bin/thinkpad-charge-threshold.sh", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                const val = parseInt(text.trim());
                if (!isNaN(val) && val >= 40 && val <= 100) {
                    page.chargeThreshold = val;
                }
            }
        }
    }

    FileView {
        id: powerConfigFile
        path: Qt.resolvedUrl(page.powerConfigPath)
        onLoaded: {
            page.adaptiveGuard = true;
            try {
                const cfg = JSON.parse(powerConfigFile.text());
                if (cfg.profiles) {
                    if (cfg.profiles.ac) page.defaultAcProfile = cfg.profiles.ac;
                    if (cfg.profiles.battery) page.defaultBatteryProfile = cfg.profiles.battery;
                    if (cfg.profiles.autoSwitch !== undefined) page.autoSwitchProfiles = cfg.profiles.autoSwitch;
                }
                if (cfg.battery) {
                    if (cfg.battery.chargeThreshold) page.chargeThreshold = cfg.battery.chargeThreshold;
                    if (cfg.battery.adaptive !== undefined) page.adaptiveCharging = cfg.battery.adaptive;
                }
            } catch (e) {
            } finally {
                page.adaptiveGuard = false;
            }
        }
    }

    // 1. Power Profiles & AC/Battery switching
    ContentSection {
        icon: "bolt"
        title: Translation.tr("Power profiles & Cooling")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Impulse.groupGap

            ImpulseText {
                Layout.fillWidth: true
                text: Translation.tr("Active profile") + "  ·  " + Translation.tr(power.statusText)
                color: Impulse.accent
            }
            ConfigSelectionArray {
                options: page.profileChoices
                currentValue: page.profileChoices[power.profiles.indexOf(power.current)]?.value
                onSelected: value => {
                    const index = page.profileChoices.findIndex(choice => choice.value === value)
                    if (index >= 0) power.selectProfile(power.profiles[index])
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Impulse.line
                Layout.topMargin: 4
                Layout.bottomMargin: 4
            }

            ConfigSwitch {
                buttonIcon: "sync"
                text: Translation.tr("Auto-switch profile when on Battery / AC")
                checked: page.autoSwitchProfiles
                onCheckedChanged: {
                    if (page.autoSwitchProfiles === checked || page.adaptiveGuard) return
                    page.autoSwitchProfiles = checked;
                    page.savePowerConfig();
                }
            }

            ImpulseReveal {
                shown: page.autoSwitchProfiles
                ColumnLayout {
                    width: parent.width
                    spacing: Impulse.gap
                    ImpulseText { text: Translation.tr("On battery"); color: Impulse.muted }
                    ConfigSelectionArray {
                        options: page.profileChoices
                        currentValue: page.defaultBatteryProfile
                        onSelected: value => {
                            page.defaultBatteryProfile = value
                            page.savePowerConfig()
                        }
                    }
                    ImpulseText { Layout.topMargin: 6; text: Translation.tr("Plugged in"); color: Impulse.muted }
                    ConfigSelectionArray {
                        options: page.profileChoices
                        currentValue: page.defaultAcProfile
                        onSelected: value => {
                            page.defaultAcProfile = value
                            page.savePowerConfig()
                        }
                    }
                }
            }
        }
    }

    // 2. ThinkPad Adaptive & Optimized Charging
    ContentSection {
        icon: "battery_charging_full"
        title: Translation.tr("Adaptive charging & Battery health")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Impulse.groupGap

            ConfigSwitch {
                buttonIcon: "health_and_safety"
                text: Translation.tr("Adaptive battery health protection")
                checked: page.adaptiveCharging
                onCheckedChanged: {
                    if (page.adaptiveGuard || checked === page.adaptiveCharging) return;
                    page.setAdaptive(checked);
                }
                StyledToolTip {
                    text: Translation.tr("Use an 80% charge limit. Turn off to restore 100%.")
                }
            }

            ConfigSelectionArray {
                options: [
                    { displayName: Translation.tr("80% (Preserve Lifespan)"), value: 80, icon: "shield" },
                    { displayName: Translation.tr("100% (Full Capacity)"), value: 100, icon: "battery_full" }
                ]
                currentValue: page.chargeThreshold
                onSelected: limit => page.setAdaptive(limit === 80)
            }

            ConfigSlider {
                buttonIcon: "tune"
                text: Translation.tr("Charge limit")
                textWidth: 120
                showValue: true
                valueDecimals: 0
                valueSuffix: "%"
                usePercentTooltip: false
                live: false
                from: 40
                to: 100
                stepSize: 5
                value: page.chargeThreshold
                onMoved: {
                    const rounded = Math.round(value)
                    if (rounded === page.chargeThreshold) return
                    page.adaptiveCharging = rounded === 80
                    page.setChargeLimit(rounded)
                    page.savePowerConfig()
                }
            }
        }
    }

    // 3. Warnings & Limits
    ContentSection {
        icon: "battery_android_alert"
        title: Translation.tr("Warnings & limits")

        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "warning"
                text: Translation.tr("Low warning")
                suffix: "%"
                value: Config.options.battery.low
                from: 0
                to: 100
                stepSize: 5
                onValueModified: {
                    Config.options.battery.low = value;
                }
            }
            ConfigSpinBox {
                icon: "dangerous"
                text: Translation.tr("Critical warning")
                suffix: "%"
                value: Config.options.battery.critical
                from: 0
                to: 100
                stepSize: 5
                onValueModified: {
                    Config.options.battery.critical = value;
                }
            }
        }
        ConfigRow {
            ConfigSwitch {
                buttonIcon: "pause"
                text: Translation.tr("Automatic suspend")
                checked: Config.options.battery.automaticSuspend
                onCheckedChanged: {
                    Config.options.battery.automaticSuspend = checked;
                }
                StyledToolTip {
                    text: Translation.tr("Automatically suspends the system when battery is low")
                }
            }
            ConfigSpinBox {
                enabled: Config.options.battery.automaticSuspend
                Layout.fillWidth: false
                text: Translation.tr("at")
                suffix: "%"
                value: Config.options.battery.suspend
                from: 0
                to: 100
                stepSize: 5
                onValueModified: {
                    Config.options.battery.suspend = value;
                }
            }
        }
        ConfigRow {
            ConfigSwitch {
                buttonIcon: "charger"
                text: Translation.tr("Full warning")
                checked: page.fullAlert
                onCheckedChanged: {
                    if (checked === page.fullAlert) return
                    Config.options.battery.full = checked ? page.previousFull : 101
                }
            }
            ConfigSpinBox {
                enabled: page.fullAlert
                Layout.fillWidth: false
                text: Translation.tr("at")
                suffix: "%"
                value: page.previousFull
                from: 0
                to: 100
                stepSize: 5
                onValueModified: if (page.fullAlert) Config.options.battery.full = value
            }
        }
    }
}
