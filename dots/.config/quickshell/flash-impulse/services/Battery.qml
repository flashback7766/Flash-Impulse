pragma Singleton

import qs.services
import qs.modules.common
import Quickshell
import Quickshell.Services.UPower
import QtQuick
import Quickshell.Io

Singleton {
    id: root
    property bool available: UPower.displayDevice?.isLaptopBattery ?? false
    property var chargeState: UPower.displayDevice?.state ?? UPowerDeviceState.Unknown
    property bool isCharging: chargeState == UPowerDeviceState.Charging
    readonly property bool isPluggedIn: !UPower.onBattery
    property real percentage: UPower.displayDevice?.percentage ?? 1
    readonly property bool allowAutomaticSuspend: Config.options.battery.automaticSuspend
    readonly property bool soundEnabled: Config.options.sounds.battery

    property bool isLow: available && (percentage <= Config.options.battery.low / 100)
    property bool isCritical: available && (percentage <= Config.options.battery.critical / 100)
    property bool isSuspending: available && (percentage <= Config.options.battery.suspend / 100)
    property bool isFull: available && Config.options.battery.full >= 0 && Config.options.battery.full <= 100 && percentage >= Config.options.battery.full / 100

    // A connected charger may pause at a charge limit. Neither warn nor
    // suspend until UPower confirms that the system is on battery.
    readonly property bool onBatteryPower: !isPluggedIn && !isCharging
    property bool isLowAndNotCharging: isLow && onBatteryPower
    property bool isCriticalAndNotCharging: isCritical && onBatteryPower
    property bool isSuspendingAndNotCharging: allowAutomaticSuspend && isSuspending && onBatteryPower
    // At 100% UPower can change directly to FullyCharged, skipping the
    // combination of "charging" and "at the target" altogether.
    property bool isFullAndPluggedIn: isFull && isPluggedIn

    property real energyRate: UPower.displayDevice?.changeRate ?? 0
    property real timeToEmpty: UPower.displayDevice?.timeToEmpty ?? 0
    property real timeToFull: UPower.displayDevice?.timeToFull ?? 0

    property real health: (function() {
        const devList = UPower.devices.values;
        for (let i = 0; i < devList.length; ++i) {
            const dev = devList[i];
            if (dev.isLaptopBattery && dev.healthSupported) {
                const health = dev.healthPercentage;
                if (health === 0) {
                    return 0.01;
                } else if (health < 1) {
                    return health * 100;
                } else {
                    return health;
                }
            }
        }
        return 0;
    })()


    onIsLowAndNotChargingChanged: {
        // A single UPower update can cross both thresholds. Read the new
        // percentage directly, before the sibling binding has to update.
        if (!root.available || !isLowAndNotCharging || percentage <= Config.options.battery.critical / 100) return;
        Quickshell.execDetached([
            "notify-send", 
            Translation.tr("Low battery"), 
            Translation.tr("Consider plugging in your device"), 
            "-u", "critical",
            "-a", "Shell",
            "--hint=int:transient:1",
        ])

        if (root.soundEnabled) Audio.playSystemSound("dialog-warning");
    }

    onIsCriticalAndNotChargingChanged: {
        if (!root.available || !isCriticalAndNotCharging) return;
        Quickshell.execDetached([
            "notify-send", 
            Translation.tr("Critically low battery"), 
            root.allowAutomaticSuspend
                ? Translation.tr("Please charge!\nAutomatic suspend triggers at %1%").arg(Config.options.battery.suspend)
                : Translation.tr("Consider plugging in your device"),
            "-u", "critical",
            "-a", "Shell",
            "--hint=int:transient:1",
        ]);

        if (root.soundEnabled) Audio.playSystemSound("suspend-error");
    }

    onIsSuspendingAndNotChargingChanged: {
        if (root.available && isSuspendingAndNotCharging) {
            Quickshell.execDetached(["bash", "-c", `systemctl suspend || loginctl suspend`]);
        }
    }

    onIsFullAndPluggedInChanged: {
        if (!root.available || !isFullAndPluggedIn) return;
        Quickshell.execDetached([
            "notify-send",
            Translation.tr("Battery full"),
            Translation.tr("Please unplug the charger"),
            "-a", "Shell",
            "--hint=int:transient:1",
        ]);

        if (root.soundEnabled) Audio.playSystemSound("complete");
    }

    onIsPluggedInChanged: {
        if (!root.available || !root.soundEnabled) return;
        if (isPluggedIn) {
            Audio.playSystemSound("power-plug")
        } else {
            Audio.playSystemSound("power-unplug")
        }
    }
}
