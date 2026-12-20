pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.functions as CF
import qs.modules.common.widgets

Rectangle {
    id: nav
    required property var pages
    required property string currentId
    property alias query: search.text
    readonly property bool searchFocused: search.activeFocus
    function normalize(value) {
        return value.toLowerCase().replace(/ё/g, "е").replace(/[-‐‑–—]/g, "")
    }
    readonly property bool filtering: query.trim().length > 0
    readonly property var results: {
        if (!filtering) return pages
        const normalized = normalize(query).trim()
        if (!normalized) return []
        const terms = normalized.split(/\s+/)
        function score(page) {
            const term = terms[0]
            const name = normalize(page.name)
            if (page.id === term || name === term) return 4
            if (page.id.startsWith(term) || name.startsWith(term)) return 3
            if (name.includes(term) || page.id.includes(term)) return 2
            return 1
        }
        return pages.filter(p => {
            const words = normalize([p.name, p.id, p.category, p.description, p.keywords].join(" "))
            return terms.every(term => words.includes(term))
        }).sort((a, b) => score(b) - score(a))
    }
    signal navigate(string destination)
    signal dismiss()
    color: Impulse.surface

    function focusSearch() {
        search.forceActiveFocus()
        search.selectAll()
    }
    function clearFilter() { search.clear() }
    function revealCurrent() {
        const i = results.findIndex(p => p.id === currentId)
        if (i >= 0) {
            links.currentIndex = i
            links.positionViewAtIndex(i, ListView.Contain)
            if (links.currentItem) {
                const entry = links.currentItem
                const end = entry.y + entry.height + 26
                if (end > links.contentY + links.height)
                    links.contentY = Math.min(links.originY + Math.max(0, links.contentHeight - links.height), end - links.height)
                else if (entry.y < links.contentY + 26)
                    links.contentY = Math.max(links.originY, entry.y - 26)
            }
        }
    }
    onCurrentIdChanged: Qt.callLater(revealCurrent)
    onResultsChanged: Qt.callLater(() => {
        if (filtering) {
            links.currentIndex = results.length ? 0 : -1
            links.positionViewAtBeginning()
        } else revealCurrent()
    })

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Impulse.cardInset
        spacing: Impulse.groupGap
        ImpulseButton {
            Layout.fillWidth: true
            implicitHeight: Impulse.rowHeight
            Accessible.name: Translation.tr("Home")
            onClicked: { nav.clearFilter(); nav.navigate("home") }
            RowLayout {
                anchors.left: parent.left
                anchors.leftMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                spacing: Impulse.controlInset
                ImpulseMark {}
                ImpulseText { text: "Flash-Impulse"; weight: 710; font.pixelSize: 18; font.letterSpacing: -0.45 }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Impulse.controlHeight
            radius: Impulse.controlRadius
            color: Impulse.field
            border.width: 1
            border.color: search.activeFocus ? Impulse.accent : Impulse.line
            Behavior on border.color { ColorAnimation { duration: Impulse.ms(145) } }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 11
                anchors.rightMargin: 6
                spacing: Impulse.gap
                MaterialSymbol { text: "search"; color: Impulse.muted; iconSize: 18 }
                TextField {
                    id: search
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    padding: 0
                    background: null
                    font.family: Appearance.font.family.main
                    font.pixelSize: 14
                    color: Impulse.ink
                    selectionColor: Impulse.warm
                    selectedTextColor: Impulse.warmInk
                    Accessible.name: placeholderText
                    placeholderText: Translation.tr("Search settings")
                    placeholderTextColor: Impulse.muted
                    Keys.onEscapePressed: {
                        if (text.length) clear()
                        else { focus = false; nav.dismiss() }
                    }
                    Keys.onDownPressed: if (links.count) links.currentIndex = (links.currentIndex + 1) % links.count
                    Keys.onUpPressed: if (links.count) links.currentIndex = (links.currentIndex + links.count - 1) % links.count
                    onAccepted: {
                        if (nav.results.length)
                            nav.navigate(nav.results[Math.max(0, Math.min(links.currentIndex, nav.results.length - 1))].id)
                    }
                }
                ImpulseText {
                    visible: !search.text && !search.activeFocus
                    Layout.rightMargin: 5
                    text: "Ctrl F"
                    font.pixelSize: 11
                    color: Impulse.muted
                }
                ImpulseButton {
                    visible: !!search.text
                    implicitWidth: Impulse.compactHeight
                    implicitHeight: Impulse.compactHeight
                    Accessible.name: Translation.tr("Clear")
                    onClicked: { search.clear(); search.forceActiveFocus() }
                    MaterialSymbol { anchors.centerIn: parent; text: "close"; color: Impulse.muted; iconSize: 16 }
                }
            }
        }
        ListView {
            id: links
            ScrollEdgeFade { target: links; color: nav.color }
            Layout.fillWidth: true
            Layout.fillHeight: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            spacing: Impulse.textGap
            model: nav.results
            ScrollBar.vertical: StyledScrollBar { implicitWidth: 8 }
            highlightMoveDuration: Impulse.ms(145)
            highlightMoveVelocity: -1
            keyNavigationWraps: true
            function openCurrent() {
                if (nav.results[currentIndex]) nav.navigate(nav.results[currentIndex].id)
            }
            Keys.onReturnPressed: openCurrent()
            Keys.onEnterPressed: openCurrent()
            Keys.onEscapePressed: {
                if (nav.filtering) nav.clearFilter()
                else nav.dismiss()
            }
            delegate: Column {
                id: entry
                required property var modelData
                required property int index
                width: links.width - 5
                readonly property bool starts: !nav.filtering && !!modelData.category
                    && nav.results[index - 1]?.category !== modelData.category
                Item {
                    width: parent.width
                    height: entry.starts ? Impulse.rowHeight : 0
                    visible: entry.starts
                    ImpulseText {
                        x: 11
                        y: 14
                        text: entry.modelData.category.toUpperCase()
                        font.letterSpacing: 1.15
                        font.pixelSize: 11
                        weight: 650
                        color: Impulse.muted
                    }
                }
                ImpulseButton {
                    id: link
                    width: entry.width
                    height: nav.filtering ? Impulse.rowHeight + 17 : Impulse.rowHeight
                    toggled: search.activeFocus || links.activeFocus
                        ? links.currentIndex === entry.index : entry.modelData.id === nav.currentId
                    colBackgroundHover: Qt.alpha(Impulse.ink, 0.055)
                    colBackgroundToggled: Qt.alpha(Impulse.accent, 0.115)
                    Accessible.name: entry.modelData.name
                    onClicked: nav.navigate(entry.modelData.id)
                    Rectangle {
                        width: 3
                        height: link.toggled ? 17 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 1.5
                        color: Impulse.accent
                        Behavior on height { ImpulseMove { time: 210 } }
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 6
                        spacing: Impulse.controlInset
                        MaterialSymbol {
                            text: entry.modelData.icon
                            rotation: entry.modelData.iconRotation ?? 0
                            color: link.toggled ? Impulse.accent : Impulse.muted
                            iconSize: 19
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            ImpulseText {
                                Layout.fillWidth: true
                                text: entry.modelData.name
                                color: link.toggled ? Impulse.accent : Impulse.ink
                                weight: link.toggled ? 655 : 515
                            }
                            ImpulseText {
                                visible: nav.filtering
                                Layout.fillWidth: true
                                text: entry.modelData.description
                                color: Impulse.muted
                                font.pixelSize: 12
                            }
                        }
                    }
                    StyledToolTip { text: entry.modelData.description; delay: 850 }
                }
            }
            ImpulseText {
                visible: !links.count
                width: parent.width - 18
                x: 9
                y: 18
                text: Translation.tr("Nothing matches “%1”").arg(nav.query.trim())
                color: Impulse.muted
                wrapMode: Text.Wrap
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
        ImpulseButton {
            id: file
            Layout.fillWidth: true
            implicitHeight: Impulse.controlHeight
            property bool copied: false
            Accessible.name: Translation.tr("Config file")
            onClicked: Qt.openUrlExternally("file://" + Directories.shellConfigPath)
            altAction: () => {
                Quickshell.clipboardText = CF.FileUtils.trimFileProtocol(Directories.shellConfigPath)
                copied = true
                reset.restart()
            }
            Timer { id: reset; interval: 1600; onTriggered: file.copied = false }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 11
                anchors.rightMargin: 10
                spacing: Impulse.gap
                MaterialSymbol { text: file.copied ? "check" : "data_object"; iconSize: 19; color: Impulse.muted }
                ImpulseText { Layout.fillWidth: true; text: file.copied ? Translation.tr("Path copied") : Translation.tr("Config file"); color: Impulse.muted }
                MaterialSymbol { iconSize: 16; text: "north_east"; color: Impulse.muted }
            }
            StyledToolTip { text: Translation.tr("Open the shell config file\nRight-click to copy its path") }
        }
    }
}
