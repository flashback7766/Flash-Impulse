import qs.modules.common
import qs.services
import QtQuick
import QtQuick.Layouts

MouseArea {
    id: root
    property bool borderless: Config.options.bar.borderless
    property bool alwaysShowAllResources: false
    implicitWidth: rowLayout.implicitWidth + 8
    implicitHeight: Appearance.sizes.barHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    RowLayout {
        id: rowLayout

        spacing: 0
        // If even the compact row cannot fit, keep all four gauges readable
        // inside their group. Leave the full size hover target in place.
        anchors.centerIn: parent
        height: parent.height
        width: Math.max(implicitWidth, root.width - 8)
        scale: width > 0 ? Math.min(1, Math.max(0, root.width - 8) / width) : 1

        BarNetworkRate {
            visible: Config.options.bar.resources.showNetworkSpeed && !root.alwaysShowAllResources
            compact: true
            Layout.rightMargin: 6
        }

        Resource {
            id: cpuMeter
            iconName: "memory"
            percentage: ResourceUsage.cpuUsage
            // Optionally show the htop-style aggregate (sum over all threads,
            // e.g. 312 when 8 threads sit at ~39%) instead of the 0-100 average.
            displayText: Config.options.bar.resources.cpuPerCoreSum
                ? `${Math.round(ResourceUsage.cpuUsageSum * 100)}` : ""
            displayTextMax: Config.options.bar.resources.cpuPerCoreSum
                ? `${ResourceUsage.cpuCoreCount * 100}` : ""
            shown: Config.options.bar.resources.alwaysShowCpu ||
                !(MprisController.activePlayer?.trackTitle?.length > 0) ||
                root.alwaysShowAllResources
            warningThreshold: Config.options.bar.resources.cpuWarningThreshold
        }

        Resource {
            // "memory" is the chip glyph, which reads as CPU — RAM takes the
            // stacked-layers one instead.
            iconName: "planner_review"
            Layout.leftMargin: cpuMeter.shown ? 6 : 0
            percentage: ResourceUsage.memoryUsedPercentage
            warningThreshold: Config.options.bar.resources.memoryWarningThreshold
        }

        Resource {
            iconName: "developer_board"
            percentage: ResourceUsage.gpuUsage / 100
            shown: Config.options.bar.resources.showGpu && ResourceUsage.gpuDetected && (
                Config.options.bar.resources.alwaysShowCpu ||
                !(MprisController.activePlayer?.trackTitle?.length > 0) ||
                root.alwaysShowAllResources)
            Layout.leftMargin: shown ? 6 : 0
            warningThreshold: Config.options.bar.resources.gpuWarningThreshold
        }

        Resource {
            // A memory chip, to sit next to the board glyph the GPU uses — the
            // pair reads as "the graphics card, and its memory".
            iconName: "memory_alt"
            percentage: ResourceUsage.vramUsedPercentage
            // On an APU vramTotal is a carve-out of system RAM, which is still
            // worth watching: it is the limit a model or a game actually hits.
            shown: Config.options.bar.resources.showVram && ResourceUsage.gpuDetected && ResourceUsage.vramTotal > 0 && (
                Config.options.bar.resources.alwaysShowCpu ||
                !(MprisController.activePlayer?.trackTitle?.length > 0) ||
                root.alwaysShowAllResources)
            Layout.leftMargin: shown ? 6 : 0
            warningThreshold: Config.options.bar.resources.vramWarningThreshold
        }

    }

    ResourcesPopup {
        hoverTarget: root
    }
}
