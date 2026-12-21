pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Rectangle {
    id: root
    property bool isOpen: false
    property bool startWithProviders: false
    property string initialQuery: ""
    signal opening()
    signal dismissed()
    function open(providers = false, query = "") {
        if (isOpen) return
        opening()
        // Reopening during the exit fade must not reuse a form with a stale key.
        if (pages.item) pages.active = false
        initialQuery = query
        startWithProviders = providers
        isOpen = true
        pages.active = Qt.binding(() => root.isOpen || root.opacity > 0)
        forceActiveFocus(Qt.PopupFocusReason)
        Qt.callLater(focusPage)
    }
    function focusPage() {
        if (!isOpen || !pages.item) return
        const page = pages.item.currentItem
        if (page?.focusPage) page.focusPage()
        else page?.forceActiveFocus()
    }
    function close() {
        if (!isOpen) return
        isOpen = false
        pages.item?.currentItem?.cancelRequest?.()
        dismissed()
    }
    function toggle() { if (isOpen) close(); else open() }
    function back() {
        const stack = pages.item
        if (stack?.currentItem?.back?.()) return
        if (stack?.depth > 1) stack.pop()
        else close()
    }
    function configure(profile, preferred = "") {
        pages.item.push(editor, {initial: profile, preferredId: preferred})
    }
    function choose(id) {
        const model = Ai.models[id]
        if (!model) return
        if (model.invalid) pages.item.push(detail, {modelId: id})
        else if (!Ai.catalog.ready(model)) {
            const provider = Ai.catalog.profile(model.providerId)
            if (provider) configure(provider, model.model)
            else pages.item.push(detail, {modelId: id})
        } else if (Ai.canSwitchChat && Ai.setModel(id, false)) close()
    }
    anchors.fill: parent
    z: 1000
    color: Impulse.base
    radius: 0
    clip: true
    enabled: isOpen
    visible: isOpen || opacity > 0
    opacity: isOpen ? 1 : 0
    transform: Translate { y: 12 * (1 - root.opacity) }
    Behavior on opacity { ImpulseMove { time: root.isOpen ? 175 : 125 } }
    Keys.onEscapePressed: back()
    MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: event => event.accepted = true }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.width > 370 ? Impulse.cardInset : Impulse.gap
        spacing: Impulse.gap
        RowLayout {
            Layout.fillWidth: true
            spacing: Impulse.tightGap
            ChatIcon {
                visible: (pages.item?.depth ?? 0) > 1
                symbol: "arrow_back"
                hint: Translation.tr("Back")
                onClicked: root.back()
            }
            ImpulseText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.leftMargin: (pages.item?.depth ?? 0) > 1 ? 0 : Impulse.tightGap
                font.pixelSize: 21
                weight: 680
                text: pages.item?.currentItem?.heading ?? Translation.tr("Models")
                animateChange: true
            }
            ChatIcon {
                visible: pages.item?.depth === 1
                hint: Translation.tr("Add provider")
                symbol: "add"
                colBackground: Impulse.warmTint
                ink: Impulse.accent
                onClicked: root.configure(Ai.catalog.newProfile())
            }
            ChatIcon {
                symbol: "close"
                hint: Translation.tr("Close")
                onClicked: root.close()
            }
        }
        Loader {
            id: pages
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            active: root.isOpen || root.opacity > 0
            sourceComponent: StackView {
                id: stack
                clip: true
                initialItem: browser
                onCurrentItemChanged: Qt.callLater(root.focusPage)
                pushEnter: Transition {
                    ImpulseMove { property: "x"; from: 25; to: 0; time: 205 }
                    ImpulseMove { property: "opacity"; from: 0; to: 1; time: 190 }
                }
                pushExit: Transition {
                    ImpulseMove { property: "x"; from: 0; to: -14; time: 175 }
                    ImpulseMove { property: "opacity"; from: 1; to: 0; time: 115 }
                }
                popEnter: Transition {
                    ImpulseMove { property: "x"; from: -14; to: 0; time: 185 }
                    ImpulseMove { property: "opacity"; from: 0; to: 1; time: 170 }
                }
                popExit: Transition {
                    ImpulseMove { property: "x"; from: 0; to: 25; time: 185 }
                    ImpulseMove { property: "opacity"; from: 1; to: 0; time: 120 }
                }
            }
        }
    }
    Component {
        id: browser
        ModelBrowser {
            providers: root.startWithProviders
            query: root.initialQuery
            onSelected: id => root.choose(id)
            onInspect: id => pages.item.push(detail, {modelId: id})
            onConfigure: profile => root.configure(profile)
        }
    }
    Component {
        id: editor
        ProviderEditor {
            onSaved: id => {
                if (id && Ai.catalog.ready(Ai.models[id]) && Ai.setModel(id, false)) root.close()
                else pages.item.pop(null)
            }
        }
    }
    Component {
        id: detail
        ModelDetails {
            onDismissed: pages.item.pop()
            onConfigure: (p, raw) => root.configure(p, raw)
        }
    }
}
