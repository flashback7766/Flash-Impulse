pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ColumnLayout {
    id: root
    property bool providers: false
    property alias query: search.text
    property bool favourites: false
    property bool readyOnly: false
    readonly property string heading: providers ? Translation.tr("Providers") : Translation.tr("Models")
    signal selected(string id)
    signal inspect(string id)
    signal configure(var profile)
    spacing: Impulse.gap
    function focusPage() {
        if (providers) root.forceActiveFocus()
        else search.forceActiveFocus()
    }
    function back() {
        if (!providers && search.text) { search.clear(); return true }
        return false
    }
    onProvidersChanged: Qt.callLater(focusPage)
    readonly property var results: {
        const terms = search.text.trim().toLowerCase().split(/\s+/).filter(Boolean)
        const groups = new Map()
        const pinned = []
        for (const id of Ai.modelList) {
            const model = Ai.models[id]
            if (!model || (readyOnly && !Ai.catalog.ready(model))) continue
            // Connections without keys belong on the Providers tab. Preserve
            // an explicitly selected stock model so it can be configured.
            if (model.source === "default" && !Ai.catalog.ready(model)
                    && id !== Ai.currentModelId && !Ai.isFavouriteModel(id)) continue
            const favourite = Ai.isFavouriteModel(id)
            if (favourites && !favourite) continue
            const name = model.providerName
            const key = (model.name + " " + model.model + " " + name + " " + id).toLowerCase()
            if (!terms.every(t => key.includes(t))) continue
            if (favourite) pinned.push({itemId: id, category: Translation.tr("Favourites") + " · " + name})
            else {
                if (!groups.has(name)) groups.set(name, [])
                groups.get(name).push({itemId: id, category: name})
            }
        }
        const out = pinned
        const current = Ai.getModel()?.providerName
        if (groups.has(current)) out.push(...groups.get(current))
        groups.forEach((rows, name) => { if (name !== current) out.push(...rows) })
        return out
    }
    onResultsChanged: Qt.callLater(resetList)
    function resetList() {
        choices.clear()
        if (results.length) choices.append(results)
        list.currentIndex = choices.count ? 0 : -1
        list.positionViewAtBeginning()
    }
    ListModel { id: choices }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Impulse.touchHeight
        color: Impulse.card
        radius: Impulse.cardRadius
        Rectangle {
            width: parent.width / 2 - 6
            height: parent.height - 8
            x: root.providers ? parent.width / 2 + 2 : 4
            y: 4
            color: Impulse.warmTint
            radius: Impulse.controlRadius
            Behavior on x { ImpulseMove { time: 205 } }
        }
        Row {
            id: tabStrip
            anchors.fill: parent
            Repeater {
                model: [Translation.tr("Models"), Translation.tr("Providers")]
                delegate: ImpulseButton {
                    id: tab
                    required property int index
                    required property string modelData
                    width: tabStrip.width / 2
                    height: tabStrip.height
                    Accessible.name: modelData
                    Accessible.role: Accessible.PageTab
                    Accessible.selected: root.providers === (index === 1)
                    colBackgroundHover: Qt.alpha(Impulse.accent, 0.07)
                    onClicked: root.providers = index === 1
                    contentItem: ImpulseText {
                        text: tab.modelData
                        weight: 630
                        horizontalAlignment: Text.AlignHCenter
                        color: tab.Accessible.selected ? Impulse.accent : Impulse.muted
                    }
                }
            }
        }
    }
    Item {
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumHeight: 0
        clip: true
        ColumnLayout {
            id: modelsPage
            anchors.fill: parent
            spacing: Impulse.gap
            enabled: !root.providers
            visible: opacity > 0
            opacity: root.providers ? 0 : 1
            transform: Translate { x: -14 * (1 - modelsPage.opacity) }
            Behavior on opacity { ImpulseMove { time: 160 } }
            ChatSearch {
                id: search
                Layout.fillWidth: true
                placeholderText: Translation.tr("Name, API ID or provider")
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onDownPressed: list.incrementCurrentIndex()
                onAccepted: if (root.results[list.currentIndex]) root.selected(root.results[list.currentIndex].itemId)
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.tightGap
                ChatAction {
                    Layout.minimumWidth: 0
                    implicitHeight: Impulse.controlHeight
                    label: Translation.tr("Ready")
                    symbol: "check_circle"
                    toggled: root.readyOnly
                    onClicked: root.readyOnly = !root.readyOnly
                }
                ChatAction {
                    Layout.minimumWidth: 0
                    implicitHeight: Impulse.controlHeight
                    label: Translation.tr("Favourites")
                    symbol: "star"
                    toggled: root.favourites
                    onClicked: root.favourites = !root.favourites
                }
                Item { Layout.fillWidth: true }
                ImpulseTrackText {
                    Layout.rightMargin: Impulse.gap
                    text: String(choices.count)
                    color: Impulse.muted
                    distance: 6
                    size: 13
                    numeric: true
                }
            }
            ImpulseText {
                Layout.fillWidth: true
                visible: !Ai.canSwitchChat
                wrapMode: Text.Wrap
                color: Impulse.accent
                text: Translation.tr("Finish or stop the current reply first")
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                StyledListView {
                    id: list
                    anchors.fill: parent
                    model: choices
                    clip: true
                    reuseItems: true
                    animateAppearance: false
                    keyNavigationEnabled: false
                    edgeColor: Impulse.base
                    spacing: Impulse.textGap
                    section.property: "category"
                    section.delegate: ImpulseText {
                        required property string section
                        width: list.width
                        height: Impulse.compactHeight
                        leftPadding: Impulse.controlInset
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 12
                        color: Impulse.muted
                        weight: 650
                        text: section
                    }
                    delegate: ModelPickerRow {
                        required property string itemId
                        modelId: itemId
                        width: Math.max(0, list.width - Impulse.gap)
                        highlighted: ListView.isCurrentItem && search.activeFocus
                        onChosen: root.selected(itemId)
                        onDetails: root.inspect(itemId)
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 2 * Impulse.gap
                    visible: !choices.count
                    spacing: Impulse.groupGap
                    ImpulseText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                        color: Impulse.muted
                        text: root.favourites ? Translation.tr("Star a model to keep it here")
                            : search.text || root.readyOnly ? Translation.tr("No model matches that")
                            : Translation.tr("Add a provider to choose your first model")
                    }
                    ChatAction {
                        Layout.alignment: Qt.AlignHCenter
                        label: Translation.tr("Connect a provider")
                        symbol: "add"
                        onClicked: root.providers = true
                    }
                }
            }
        }
        ProviderList {
            id: providersPage
            anchors.fill: parent
            enabled: root.providers
            visible: opacity > 0
            opacity: root.providers ? 1 : 0
            transform: Translate { x: 14 * (1 - providersPage.opacity) }
            Behavior on opacity { ImpulseMove { time: 160 } }
            onConfigure: profile => root.configure(profile)
        }
    }
}
