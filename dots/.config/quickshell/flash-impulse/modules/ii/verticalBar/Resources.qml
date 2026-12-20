import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.ii.bar as Bar

MouseArea {
    id: root
    property bool alwaysShowAllResources: false
    implicitHeight: columnLayout.implicitHeight
    implicitWidth: columnLayout.implicitWidth
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    ColumnLayout {
        id: columnLayout
        spacing: Impulse.gap
        anchors.fill: parent

        Column {
            Layout.alignment: Qt.AlignHCenter
            visible: Config.options.bar.resources.showNetworkSpeed
            ImpulseText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ResourceUsage.networkLabel
                font.pixelSize: 10
                color: Impulse.muted
            }
            ImpulseText {
                horizontalAlignment: Text.AlignHCenter
                width: Appearance.sizes.verticalBarWidth - 4
                text: ResourceUsage.rate(ResourceUsage.networkSample?.down).replace(" ", "\n")
                font.pixelSize: 11
            }
        }

        Resource {
            Layout.alignment: Qt.AlignHCenter
            iconName: "memory"
            percentage: ResourceUsage.cpuUsage
            warningThreshold: Config.options.bar.resources.cpuWarningThreshold
        }

        Resource {
            Layout.alignment: Qt.AlignHCenter
            iconName: "planner_review"
            percentage: ResourceUsage.memoryUsedPercentage
            warningThreshold: Config.options.bar.resources.memoryWarningThreshold
        }

        Resource {
            Layout.alignment: Qt.AlignHCenter
            visible: Config.options.bar.resources.showGpu && ResourceUsage.gpuDetected
            iconName: "developer_board"
            percentage: ResourceUsage.gpuUsage / 100
            warningThreshold: Config.options.bar.resources.gpuWarningThreshold
        }

        Resource {
            Layout.alignment: Qt.AlignHCenter
            visible: Config.options.bar.resources.showVram && ResourceUsage.gpuDetected && ResourceUsage.vramTotal > 0
            iconName: "memory_alt"
            percentage: ResourceUsage.vramUsedPercentage
            warningThreshold: Config.options.bar.resources.vramWarningThreshold
        }

    }

    Bar.ResourcesPopup {
        hoverTarget: root
    }
}
