pragma ComponentBehavior: Bound
import QtQuick

// qml6 runs this only on the offscreen platform. A single home pose is
// passed in memory. Never open a QML file from the imported package.
Window {
    id: window
    width: 1024
    height: 640
    visible: true
    readonly property var job: JSON.parse(Qt.atob(Qt.application.arguments.slice(-1)[0]))
    Loader {
        id: preview
        anchors.fill: parent
        Component.onCompleted: setSource(Qt.resolvedUrl("../../modules/ii/background/ModelView.qml"), window.job)
        onStatusChanged: if (status === Loader.Error) Qt.exit(1)
    }
    Timer {
        interval: 120
        running: preview.item?.ready === true
        onTriggered: preview.grabToImage(image => Qt.exit(image.saveToFile("tile.png") ? 0 : 1))
    }
    Timer { interval: 5000; running: true; onTriggered: Qt.exit(1) }
}
