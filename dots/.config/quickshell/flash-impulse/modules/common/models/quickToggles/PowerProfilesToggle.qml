import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Power Profile")
    toggled: PowerProfiles.profile !== PowerProfile.Balanced
    readonly property int current: PowerProfiles.profile
    readonly property list<int> profiles: PowerProfiles.hasPerformanceProfile
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
        : [PowerProfile.PowerSaver, PowerProfile.Balanced]

    function symbolFor(profile: int): string {
        switch (profile) {
        case PowerProfile.PowerSaver: return "energy_savings_leaf"
        case PowerProfile.Performance: return "bolt"
        default: return "balance"
        }
    }
    function labelFor(profile: int): string {
        switch (profile) {
        case PowerProfile.PowerSaver: return "Power Saver"
        case PowerProfile.Performance: return "Performance"
        default: return "Balanced"
        }
    }
    function selectProfile(profile: int) {
        if (profiles.includes(profile) && current !== profile)
            PowerProfiles.profile = profile
    }

    icon: symbolFor(current)
    statusText: labelFor(current)
    mainAction: () => selectProfile(profiles[(profiles.indexOf(current) + 1) % profiles.length])
    tooltipText: Translation.tr("Click to cycle through power profiles")
}
