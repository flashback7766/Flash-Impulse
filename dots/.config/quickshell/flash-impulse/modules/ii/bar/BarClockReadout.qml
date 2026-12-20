import QtQuick
import QtQuick.Layouts
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services

MouseArea {
    id: clock
    required property bool showDate
    implicitWidth: date.implicitWidth + 6
    implicitHeight: 34
    hoverEnabled: !Config.options.bar.tooltips.clickToShow
    onClicked: if (!Config.options.bar.tooltips.clickToShow) GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    RowLayout {
        id: date
        anchors.centerIn: parent
        spacing: 10
        ImpulseText {
            Layout.alignment: Qt.AlignBaseline
            // Center the smaller date optically against the taller time digits.
            transform: Translate { y: -1 }
            visible: clock.showDate
            color: Impulse.muted
            text: Qt.locale(Translation.languageCode).toString(DateTime.clock.date, "ddd, d MMM")
            weight: 550
        }
        ImpulseText {
            Layout.alignment: Qt.AlignBaseline
            transform: Translate { y: clock.showDate ? 1 : 0 }
            text: DateTime.time
            font.pixelSize: 16
            weight: 680
            font.letterSpacing: 0.35
        }
    }
    ClockWidgetPopup { hoverTarget: clock }
}
