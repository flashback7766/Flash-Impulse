pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.services

// Only open pickers list system fonts. Recycle rows and render the sample
// in one selected family rather than loading hundreds of font engines.
Popup {
    id: picker
    required property bool monospace
    required property string current
    signal picked(string family)
    property var families: []
    readonly property var matches: {
        const part = search.text.trim().toLowerCase()
        return part ? families.filter(font => font.toLowerCase().includes(part)) : families
    }
    onMatchesChanged: Qt.callLater(selectMatch)
    function selectMatch() {
        if (!visible) return
        list.currentIndex = matches.length ? Math.max(0, matches.indexOf(current)) : -1
        if (list.currentIndex >= 0) list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }
    width: Math.min(410, Overlay.overlay.width - 2 * Impulse.panelInset)
    height: Math.min(390, Overlay.overlay.height - 2 * Impulse.panelInset)
    parent: Overlay.overlay
    anchors.centerIn: parent
    padding: Impulse.cardInset
    focus: true
    modal: true
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape
    background: Rectangle { color: Impulse.base; radius: Impulse.panelRadius }
    Overlay.modal: Rectangle { color: "#35000000" }
    enter: Transition { ImpulseMove { property: "opacity"; from: 0; to: 1; time: 150 } }
    onOpened: {
        if (monospace) mono.running = true
        else families = Qt.fontFamilies()
        search.forceActiveFocus()
    }
    onClosed: {
        search.clear()
        families = []
    }
    Process {
        id: mono
        command: ["fc-list", ":spacing=100", "--format", "%{family[0]}\\n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const names = text.trim().split("\n").filter(name => !!name && !/emoji|symbols|cursor/i.test(name))
                picker.families = Array.from(new Set(names)).sort()
            }
        }
        onExited: code => {
            if (code !== 0 || !picker.families.length)
                picker.families = Qt.fontFamilies().filter(font => /mono|courier|console/i.test(font))
        }
    }
    contentItem: ColumnLayout {
        spacing: Impulse.gap
        TextField {
            id: search
            Layout.fillWidth: true
            implicitHeight: Impulse.rowHeight
            placeholderText: Translation.tr("Search fonts")
            placeholderTextColor: Impulse.muted
            color: Impulse.ink
            font.family: Appearance.font.family.main
            font.pixelSize: 14
            leftPadding: Impulse.cardInset
            background: Rectangle { color: Impulse.field; radius: Impulse.controlRadius }
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            onAccepted: {
                if (list.currentIndex < 0 || !list.count) return
                picker.picked(picker.matches[list.currentIndex])
                picker.close()
            }
        }
        ImpulseText {
            Layout.fillWidth: true
            visible: !list.count
            horizontalAlignment: Text.AlignHCenter
            text: Translation.tr("Nothing matched")
            color: Impulse.muted
        }
        StyledListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: picker.matches
            edgeColor: Impulse.base
            clip: true
            reuseItems: true
            animateAppearance: false
            spacing: Impulse.textGap
            delegate: ImpulseButton {
                id: row
                required property string modelData
                required property int index
                width: list.width - Impulse.gap
                implicitHeight: Impulse.rowHeight
                toggled: ListView.isCurrentItem
                Accessible.name: modelData
                onClicked: { picker.picked(modelData); picker.close() }
                contentItem: RowLayout {
                    ImpulseText {
                        Layout.fillWidth: true
                        Layout.leftMargin: Impulse.gap
                        text: row.modelData
                        color: row.toggled ? Impulse.accent : Impulse.ink
                    }
                    MaterialSymbol {
                        visible: picker.current === row.modelData
                        text: "check"
                        color: Impulse.accent
                        iconSize: 18
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.preferredHeight: Impulse.rowHeight
            visible: list.count > 0
            color: Impulse.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: picker.matches[list.currentIndex] || Appearance.font.family.main
            font.pixelSize: 23
            fontSizeMode: Text.Fit
            minimumPixelSize: 13
            text: picker.monospace ? "$ ls -la   0O  1l  []  {}" : "09:41   Aa Бб   123"
        }
    }
}
