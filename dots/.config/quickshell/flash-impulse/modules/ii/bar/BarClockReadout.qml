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
    onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    RowLayout {
        id: date
        anchors.centerIn: parent
        transform: ImpulsePop { item: date; hovered: clock.containsMouse }
        spacing: 10
        ImpulseText {
            visible: clock.showDate
            color: Impulse.muted
            text: Qt.locale(Translation.languageCode).toString(DateTime.clock.date, "ddd, d MMM")
            weight: 550
        }
        ImpulseText { roll: true; text: DateTime.time; font.pixelSize: 16; weight: 680; font.letterSpacing: 0.35 }
    }
    ClockWidgetPopup { hoverTarget: clock }
}
