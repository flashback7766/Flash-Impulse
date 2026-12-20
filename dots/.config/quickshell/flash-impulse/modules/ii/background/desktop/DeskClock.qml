import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

Item {
    id: root
    required property bool editing

    implicitWidth: 240
    implicitHeight: 112

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: Impulse.textGap

        ImpulseText {
            id: timeText
            Layout.fillWidth: true
            Layout.fillHeight: true
            text: DateTime.time
            color: Impulse.ink
            font.pixelSize: Math.min(128, Math.round(root.height * 0.57))
            fontSizeMode: Text.Fit
            minimumPixelSize: 26
            style: Text.Raised
            styleColor: Qt.alpha(Impulse.base, 0.4)
            font.features: ({ "tnum": 1 })
            weight: 650
            verticalAlignment: Text.AlignVCenter
        }

        ImpulseText {
            Layout.fillWidth: true
            text: DateTime.collapsedCalendarFormat
            color: Impulse.ink
            font.pixelSize: Math.min(24, Math.round(root.height * 0.115))
            weight: 530
        }
    }
}
