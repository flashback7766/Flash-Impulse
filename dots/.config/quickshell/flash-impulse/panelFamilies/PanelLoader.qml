import QtQuick
import Quickshell

import qs.modules.common

LazyLoader {
    id: panel
    // LazyLoader releases the old component with deleteLater(). Its IPC
    // registrations must be gone before the replacement claims them.
    property Timer resumeTimer: Timer { interval: 90; onTriggered: panel.restarting = false }
    property bool extraCondition: true
    property bool restarting: false
    active: Config.ready && extraCondition && !restarting
    function restart() {
        if (!active) return;
        restarting = true;
        resumeTimer.restart();
    }
}
