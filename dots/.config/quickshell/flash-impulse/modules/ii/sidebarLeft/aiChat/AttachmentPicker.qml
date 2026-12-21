pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Browse inside the layer surface so opening a file chooser never dismisses
// the sidebar's focus grab. Only the open picker watches a directory.
ChatFlyout {
    id: root
    preferredWidth: 448
    preferredHeight: Math.min(472, Math.max(262, anchorY - Impulse.gap))
    alignRight: true
    property string directory: Quickshell.env("HOME") || "/"
    onIsOpenChanged: if (isOpen) Qt.callLater(focusSearch)
    function focusSearch() {
        if (isOpen) body.item?.focusSearch()
    }
    Loader {
        id: body
        anchors.fill: parent
        anchors.margins: Impulse.controlInset
        active: root.visible
        sourceComponent: ColumnLayout {
            id: content
            spacing: Impulse.iconGap
            function focusSearch() { query.forceActiveFocus() }
            function visit(path) {
                root.directory = path || "/"
                query.clear()
                query.forceActiveFocus()
                files.positionViewAtBeginning()
            }
            function choose() {
                if (!files.currentItem || !files.currentItem.filePath) return
                if (files.currentItem.fileIsDir) visit(files.currentItem.filePath)
                else {
                    Ai.attachFile(files.currentItem.filePath)
                    root.close()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Impulse.tightGap
                ChatIcon {
                    hint: Translation.tr("Parent folder")
                    symbol: "arrow_upward"
                    enabled: root.directory !== "/"
                    onClicked: content.visit(root.directory.slice(0, root.directory.lastIndexOf("/")))
                }
                ImpulseText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.directory
                    elide: Text.ElideLeft
                    weight: 620
                }
                ChatIcon {
                    hint: Translation.tr("Show hidden files")
                    symbol: "visibility"
                    id: hidden
                    onClicked: toggled = !toggled
                }
                ChatIcon {
                    hint: Translation.tr("Close (Esc)")
                    symbol: "close"
                    onClicked: root.close()
                }
            }
            ChatSearch {
                id: query
                Layout.fillWidth: true
                placeholderText: Translation.tr("Search files in this folder")
                Keys.onUpPressed: files.decrementCurrentIndex()
                Keys.onDownPressed: files.incrementCurrentIndex()
                onAccepted: content.choose()
                onTextChanged: files.currentIndex = 0
                Keys.onEscapePressed: root.close()
            }
            FolderListModel {
                id: folder
                folder: "file://" + root.directory.split("/").map(piece => encodeURIComponent(piece)).join("/")
                // FolderListModel always lets directories through nameFilters.
                // Search files only so Enter selects the first matching file.
                showDirs: !query.text.length
                showDirsFirst: true
                showHidden: hidden.toggled
                showOnlyReadable: true
                caseSensitive: false
                sortCaseSensitive: false
                nameFilters: query.text.length ? ["*" + query.text + "*"] : ["*"]
                onStatusChanged: if (status === FolderListModel.Ready) files.currentIndex = count ? 0 : -1
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ImpulseText {
                    anchors.centerIn: parent
                    visible: !files.count && folder.status === FolderListModel.Ready
                    text: Translation.tr("Nothing matched")
                    color: Impulse.muted
                }
                StyledListView {
                    id: files
                    anchors.fill: parent
                    model: folder
                    edgeColor: Impulse.surface
                    spacing: Impulse.textGap
                    clip: true
                    animateAppearance: false
                    reuseItems: true
                    delegate: ImpulseButton {
                        id: entry
                        required property string fileName
                        required property string filePath
                        required property bool fileIsDir
                        required property int index
                        width: files.width - Impulse.gap
                        implicitHeight: Impulse.rowHeight
                        toggled: ListView.isCurrentItem
                        colBackgroundHover: Impulse.raised
                        Accessible.name: fileName
                        onClicked: {
                            files.currentIndex = index
                            content.choose()
                        }
                        contentItem: RowLayout {
                            spacing: Impulse.gap
                            MaterialSymbol {
                                Layout.leftMargin: Impulse.gap
                                iconSize: 19
                                text: entry.fileIsDir ? "folder" : "description"
                                color: entry.fileIsDir ? Impulse.accent : Impulse.muted
                            }
                            ImpulseText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                elide: Text.ElideMiddle
                                text: entry.fileName
                            }
                            MaterialSymbol {
                                Layout.rightMargin: Impulse.gap
                                text: entry.fileIsDir ? "chevron_right" : "attach_file"
                                iconSize: 17
                                color: Impulse.muted
                            }
                        }
                    }
                }
            }
        }
    }
}
