pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "../../../../services/ai/providerProfiles.js" as Profiles

ColumnLayout {
    id: root
    required property string providerName
    required property bool go
    required property bool cut
    property var rows: []
    property var selected: []
    property bool selectedOnly: false
    property bool manual: false
    signal apply(var rows)
    readonly property var matches: Profiles.filteredModels(rows, input)
    readonly property var filtered: selectedOnly ? matches.filter(m => selection.has(m.id)) : matches
    readonly property var selection: new Set(selected)
    readonly property string input: go ? search.text.trim().replace(/^opencode-go\//i, "") : search.text.trim()
    readonly property bool canAdd: Profiles.validModel(input) && !rows.some(m => m.id === input)
    spacing: Impulse.gap

    function focusPage() { search.forceActiveFocus() }
    function row(model) {
        const label = Ai.catalog.pretty(model.id, model.name)
        return Object.assign(Profiles.modelRow(model), {label, search: (label + " " + model.id).toLowerCase()})
    }
    function prepare(found, saved, preferred) {
        search.clear()
        selectedOnly = false
        manual = !found.length
        const merged = new Map()
        for (const m of saved) merged.set(m.id, m)
        for (const m of found) {
            if (!Profiles.validModel(m.id)) continue
            const savedEffort = merged.get(m.id)?.effort
            merged.set(m.id, savedEffort ? Object.assign({}, m, {effort: savedEffort}) : m)
        }
        if (preferred && !merged.has(preferred)) merged.set(preferred, {id: preferred})
        rows = Array.from(merged.values()).map(row)
        selected = saved.map(m => m.id)
        if (preferred) selected = [preferred, ...selected.filter(s => s !== preferred)]
    }
    function add() {
        if (!canAdd) return
        const id = input
        rows = [row({id}), ...rows]
        selected = [id, ...selected]
        search.clear()
        list.positionViewAtBeginning()
        search.forceActiveFocus()
    }
    function flip(id) {
        selected = selection.has(id) ? selected.filter(s => s !== id) : [...selected, id]
    }
    function commit() {
        const byId = new Map(rows.map(m => [m.id, m]))
        apply(selected.map(id => byId.get(id)).filter(Boolean))
    }
    RowLayout {
        Layout.fillWidth: true
        ImpulseText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.providerName
            color: Impulse.accent
            weight: 660
        }
        ChatAction {
            toggled: root.selectedOnly
            label: Translation.tr("Selected · %1").arg(root.selected.length)
            onClicked: root.selectedOnly = !root.selectedOnly
        }
    }
    RowLayout {
        Layout.fillWidth: true
        ChatSearch {
            id: search
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            placeholderText: root.manual ? Translation.tr("Enter model ID") : Translation.tr("Find or enter a model ID")
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onDownPressed: list.incrementCurrentIndex()
            onTextChanged: list.currentIndex = 0
            onAccepted: {
                if (root.canAdd && (!root.filtered.length || root.manual)) root.add()
                else if (root.filtered[list.currentIndex]) root.flip(root.filtered[list.currentIndex].id)
            }
        }
        ChatIcon {
            hint: Translation.tr("Add this exact ID")
            symbol: "add"
            enabled: root.canAdd
            colBackground: root.canAdd ? Impulse.warmTint : "transparent"
            ink: root.canAdd ? Impulse.accent : Impulse.muted
            onClicked: root.add()
        }
    }
    ImpulseText {
        Layout.fillWidth: true
        font.pixelSize: 12
        text: root.cut ? Translation.tr("Partial list · add missing IDs with +")
            : root.canAdd && (!root.filtered.length || root.manual)
                ? "+  " + Ai.catalog.pretty(root.input)
                : Translation.tr("The first selected model becomes active.")
        color: Impulse.muted
        wrapMode: Text.Wrap
    }
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        ImpulseText {
            anchors.centerIn: parent
            width: parent.width - 2 * Impulse.cardInset
            visible: !list.count
            text: root.selectedOnly ? Translation.tr("No models selected")
                : root.canAdd ? Translation.tr("Press Enter to add this ID")
                : Translation.tr("Paste a model ID and press +")
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            color: Impulse.muted
        }
        StyledListView {
            id: list
            anchors.fill: parent
            model: root.filtered
            edgeColor: Impulse.base
            animateAppearance: false
            clip: true
            reuseItems: true
            keyNavigationEnabled: false
            spacing: Impulse.tightGap
            delegate: ImpulseButton {
                id: entry
                required property var modelData
                required property int index
                width: list.width - Impulse.gap
                implicitHeight: 60
                toggled: root.selection.has(modelData.id)
                Accessible.role: Accessible.CheckBox
                Accessible.checked: toggled
                Accessible.name: modelData.label
                colBackground: ListView.isCurrentItem && search.activeFocus ? Impulse.card : "transparent"
                onClicked: {
                    list.currentIndex = index
                    root.flip(modelData.id)
                }
                contentItem: RowLayout {
                    spacing: Impulse.gap
                    ColumnLayout {
                        Layout.leftMargin: Impulse.controlInset
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: Impulse.textGap
                        ImpulseText {
                            id: title
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            color: entry.toggled ? Impulse.accent : Impulse.ink
                            weight: 640
                            text: entry.modelData.label
                        }
                        ImpulseText {
                            id: slug
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            font.pixelSize: 12
                            elide: Text.ElideMiddle
                            color: Impulse.muted
                            text: entry.modelData.id
                        }
                    }
                    ImpulseText {
                        visible: !!entry.modelData.contextWindow && entry.width >= 340
                        font.pixelSize: 12
                        color: Impulse.muted
                        text: entry.modelData.contextWindow >= 1000000
                            ? String(Math.round(entry.modelData.contextWindow / 10000) / 100) + "M"
                            : Math.round(entry.modelData.contextWindow / 1000) + "k"
                    }
                    Rectangle {
                        Layout.rightMargin: Impulse.cardInset
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: Impulse.smallRadius
                        color: entry.toggled ? Impulse.warm : "transparent"
                        border.color: entry.toggled ? Impulse.warm : Impulse.muted
                        Behavior on color { ColorAnimation { duration: Impulse.ms(150) } }
                        Behavior on border.color { ColorAnimation { duration: Impulse.ms(150) } }
                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "check"
                            iconSize: 16
                            color: Impulse.warmInk
                            opacity: entry.toggled ? 1 : 0
                            scale: 0.7 + opacity * 0.3
                            Behavior on opacity { ImpulseMove { time: 155 } }
                        }
                    }
                }
                StyledToolTip { text: title.truncated || slug.truncated ? title.text + "\n" + slug.text : "" }
            }
        }
    }
    ChatAction {
        Layout.fillWidth: true
        primary: true
        label: Translation.tr("Save and use · %1").arg(root.selected.length)
        symbol: "check"
        enabled: root.selected.length > 0 && Ai.canSwitchChat
        onClicked: root.commit()
    }
}
