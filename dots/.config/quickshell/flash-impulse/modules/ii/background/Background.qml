pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas
import qs.modules.common.functions as CF
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

import qs.modules.ii.background.desktop
import qs.modules.ii.background.widgets
import qs.modules.ii.background.widgets.clock
import qs.modules.ii.background.widgets.weather

Variants {
    id: root
    model: Quickshell.screens

    PanelWindow {
        id: bgRoot

        required property var modelData

        // Hide when fullscreen
        property list<HyprlandWorkspace> workspacesForMonitor: Hyprland.workspaces.values.filter(workspace => workspace.monitor && workspace.monitor.name == monitor?.name)
        property var activeWorkspaceWithFullscreen: workspacesForMonitor.filter(workspace => ((workspace.toplevels.values.filter(window => window.wayland?.fullscreen)[0] != undefined) && workspace.active))[0]
        visible: !activeWorkspaceWithFullscreen || !Config.options.background.hideWhenFullscreen

        // Workspaces
        property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        property list<var> relevantWindows: HyprlandData.windowList.filter(win => win.monitor == monitor?.id && win.workspace.id >= 0).sort((a, b) => a.workspace.id - b.workspace.id)
        property int firstWorkspaceId: relevantWindows[0]?.workspace.id || 1
        property int lastWorkspaceId: relevantWindows[relevantWindows.length - 1]?.workspace.id || 10
        property int workspaceChunkSize: Config?.options.bar.workspaces.shown ?? 10
        property int totalWorkspaces: Math.ceil(lastWorkspaceId / workspaceChunkSize) * workspaceChunkSize
        // Wallpaper
        readonly property bool wallpaperIsVideo: WallpaperSource.video
        readonly property string wallpaperPath: WallpaperSource.still
        readonly property bool wallpaperSafetyTriggered: WallpaperSource.hidden
            || (activeWallpaperPath !== WallpaperSource.still && WallpaperSource.sensitive(activeWallpaperPath))
        readonly property real parallaxRation: Config.options.background.parallax.workspaceZoom
        property string activeWallpaperPath: ""
        property size wallpaperNativeSize: Qt.size(modelData.width, modelData.height)
        readonly property int wallpaperWidth: wallpaperNativeSize.width
        readonly property int wallpaperHeight: wallpaperNativeSize.height
        readonly property real minSuitableScale: Math.max(modelData.width / wallpaperNativeSize.width, modelData.height / wallpaperNativeSize.height)
        property real effectiveWallpaperScale: minSuitableScale * parallaxRation
        property real scaledWallpaperWidth: wallpaperNativeSize.width * effectiveWallpaperScale
        property real scaledWallpaperHeight: wallpaperNativeSize.height * effectiveWallpaperScale
        property real parallaxTotalPixelsX: Math.max(0, scaledWallpaperWidth - screen.width)
        property real parallaxTotalPixelsY: Math.max(0, scaledWallpaperHeight - screen.height)
        readonly property bool verticalParallax: (Config.options.background.parallax.autoVertical && wallpaperHeight > wallpaperWidth) || Config.options.background.parallax.vertical
        readonly property bool editing: GlobalStates.desktopEditor === modelData.name && !GlobalStates.screenLocked
        WlrLayershell.keyboardFocus: !GlobalStates.screenLocked && (editing || board.acceptsKeyboard)
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        onVisibleChanged: if (!visible && editing) GlobalStates.desktopEditor = ""
        Connections {
            target: GlobalStates
            function onCollectLockLayout(parts, tilts) {
                // Sample the displayed parallax once, before hover leaves
                // the desktop. The pointer may still be easing into place.
                if (orbit.item && bgRoot.visible && !bgRoot.activeWorkspaceWithFullscreen)
                    tilts[bgRoot.modelData.name] = orbit.item.pointer
            }
            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) GlobalStates.desktopEditor = ""
            }
        }

        // Layer props
        screen: modelData
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "quickshell:background"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: {
            if (!bgRoot.wallpaperSafetyTriggered || bgRoot.wallpaperIsVideo)
                return "transparent";
            return CF.ColorUtils.mix(Appearance.colors.colLayer0, Appearance.colors.colPrimary, 0.75);
        }
        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        readonly property var legacyWeatherBox: {
            const item = legacyWeatherLoader.item
            if (!legacyWeatherLoader.shown || !legacyWeatherLoader.visible || legacyWeatherLoader.opacity <= 0
                    || !item || !item.visible || item.opacity <= 0 || item.width <= 0 || item.height <= 0)
                return null
            return {
                x: widgetCanvas.x + legacyWeatherLoader.x + item.x,
                y: widgetCanvas.y + legacyWeatherLoader.y + item.y,
                w: item.width,
                h: item.height
            }
        }
        readonly property var classicPlacement: {
            const item = legacyClockLoader.item
            if (!item || item.width <= 0 || item.height <= 0 || GlobalStates.desktopSuspended
                    || Config.options.background.widgets.clock.showOnlyWhenLocked) return null
            return {x: widgetCanvas.x + legacyClockLoader.x + item.x,
                    y: widgetCanvas.y + legacyClockLoader.y + item.y, w: item.width, h: item.height}
        }
        onClassicPlacementChanged: if (classicPlacement) DesktopClocks.classic(modelData.name, classicPlacement)
        readonly property var legacyClockBox: {
            if (!bgRoot.visible || bgRoot.editing || GlobalStates.desktopSuspended || !!bgRoot.activeWorkspaceWithFullscreen)
                return null
            const cfg = Config.options.background.widgets.clock
            if (!cfg.enable || cfg.showOnlyWhenLocked) return null
            const item = legacyClockLoader.item
            if (!legacyClockLoader.shown || !legacyClockLoader.visible || legacyClockLoader.opacity <= 0
                    || !item || !item.visible || item.opacity <= 0 || item.width <= 0 || item.height <= 0)
                return null
            const box = classicPlacement
            if (!box) return null
            if ((legacyWeatherBox && board.rectsOverlap(box, legacyWeatherBox)) || board.overlapsWidget(box, -1))
                return null
            const hasDate = item.clockStyle === "digital" ? cfg.digital.showDate
                : cfg.cookie.dateInClock && cfg.cookie.dateStyle !== "hide"
            return { x: box.x, y: box.y, w: box.w, h: box.h, date: hasDate }
        }
        readonly property var desktopClockBox: {
            if (!bgRoot.visible || bgRoot.editing || GlobalStates.desktopSuspended || !!bgRoot.activeWorkspaceWithFullscreen)
                return null
            if (board.legacyClock) return legacyClockBox
            const box = board.clockBox
            if (!box || (legacyWeatherBox && board.rectsOverlap(box, legacyWeatherBox))) return null
            return box
        }
        onDesktopClockBoxChanged: DesktopClocks.report(bgRoot.modelData?.name, desktopClockBox)

        Component.onCompleted: {
            if (bgRoot.wallpaperPath !== "") Qt.callLater(bgRoot.updateZoomScale)
            DesktopClocks.report(bgRoot.modelData?.name, bgRoot.desktopClockBox);
        }
        Component.onDestruction: {
            DesktopClocks.report(bgRoot.modelData?.name, null)
            DesktopClocks.classic(bgRoot.modelData?.name, null)
        }

        // During output hotplug the first path binding can be evaluated by
        // the safety policy. Complete that binding before changing image state.
        onWallpaperPathChanged: Qt.callLater(bgRoot.updateZoomScale)

        // Wallpaper zoom scale
        function applyFallbackWallpaperSize() {
            wallpaperSizeFallbackTimer.stop();
            if (bgRoot.wallpaperPath === "" || bgRoot.activeWallpaperPath === bgRoot.wallpaperPath) return;
            bgRoot.wallpaperNativeSize = Qt.size(bgRoot.modelData.width, bgRoot.modelData.height);
            bgRoot.activeWallpaperPath = bgRoot.wallpaperPath;
        }
        function updateZoomScale() {
            wallpaperSizeFallbackTimer.stop();
            getWallpaperSizeProc.path = "";
            getWallpaperSizeProc.running = false;
            if (bgRoot.wallpaperPath === "") {
                bgRoot.activeWallpaperPath = "";
                return;
            }
            getWallpaperSizeProc.path = bgRoot.wallpaperPath;
            getWallpaperSizeProc.running = true;
            if (!getWallpaperSizeProc.running) {
                bgRoot.applyFallbackWallpaperSize();
            } else {
                wallpaperSizeFallbackTimer.restart();
            }
        }
        Timer {
            id: wallpaperSizeFallbackTimer
            interval: 250
            repeat: false
            onTriggered: bgRoot.applyFallbackWallpaperSize()
        }
        Process {
            id: getWallpaperSizeProc
            property string path: ""
            command: ["magick", "identify", "-format", "%w %h", path]
            stdout: StdioCollector {
                id: wallpaperSizeOutputCollector
                onStreamFinished: {
                    const targetPath = getWallpaperSizeProc.path;
                    if (targetPath === "" || targetPath !== bgRoot.wallpaperPath) return;
                    wallpaperSizeFallbackTimer.stop();
                    const output = wallpaperSizeOutputCollector.text.trim();
                    const [width, height] = output.split(/\s+/).map(Number);
                    if (width > 0 && height > 0) {
                        bgRoot.wallpaperNativeSize = Qt.size(width, height);
                        bgRoot.activeWallpaperPath = targetPath;
                    } else {
                        bgRoot.applyFallbackWallpaperSize();
                    }
                }
            }
            onRunningChanged: {
                if (!running && getWallpaperSizeProc.path === bgRoot.wallpaperPath && bgRoot.activeWallpaperPath !== bgRoot.wallpaperPath)
                    Qt.callLater(bgRoot.applyFallbackWallpaperSize);
            }
        }

        Item {
            anchors.fill: parent

            // Share the passive pointer position with the wallpaper. Keep
            // taps, scrolling and drags owned by the widgets above it.
            HoverHandler {
                id: hover
                blocking: false
                enabled: wallpaper.motion
            }
            PointHandler {
                id: touch
                target: null
                acceptedDevices: PointerDevice.TouchScreen
                enabled: wallpaper.motion
            }

            // Wallpaper
            Item {
                id: wallpaper
                readonly property bool live: WallpaperSource.live && !bgRoot.wallpaperSafetyTriggered
                    && GraphicsInfo.api !== GraphicsInfo.Software && !shaderFailed
                readonly property bool lunar: live && WallpaperSource.moon
                readonly property bool motion: live && visible && !GlobalStates.screenLocked
                    && !bgRoot.editing && !bgRoot.activeWorkspaceWithFullscreen && Impulse.continuous
                readonly property point contact: touch.active ? touch.point.position : hover.point.position
                property bool shaderFailed: false
                visible: !bgRoot.wallpaperIsVideo && (live || still.status === Image.Ready)
                Loader {
                    id: orbit
                    anchors.fill: parent
                    active: wallpaper.live
                    sourceComponent: Orbit {
                        interactive: wallpaper.motion
                        // Keep workspace movement in the same coordinates as
                        // the lock handoff, independent of the monitor shape.
                        property real panX: lunar && Impulse.continuous ? (wallpaper.usedFractionX - 0.5) * 2 : 0
                        property real panY: lunar && Impulse.continuous ? (wallpaper.usedFractionY - 0.5) * 2 : 0
                        Behavior on panX { NumberAnimation { duration: Impulse.ms(520); easing.type: Easing.OutCubic } }
                        Behavior on panY { NumberAnimation { duration: Impulse.ms(520); easing.type: Easing.OutCubic } }
                        pointer: Qt.vector2d(depthX + reveal * panX, depthY + reveal * panY)
                        reveal: WallpaperSource.animateLock && !GlobalStates.screenLocked && !bgRoot.activeWorkspaceWithFullscreen
                            ? GlobalStates.desktopReveal : 0
                        aim: touch.active || hover.hovered
                            ? Qt.point(wallpaper.contact.x - wallpaper.x, wallpaper.contact.y - wallpaper.y)
                            : Qt.point(width / 2, height / 2)
                        onStatusChanged: if (status === ShaderEffect.Error) wallpaper.shaderFailed = true
                    }
                }

                // The initial terrain decode is asynchronous. A small local
                // preview keeps an unrelated Orbit frame out of the first paint.
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    opacity: orbit.item?.loadingMoon ? 1 : 0
                    visible: opacity > 0
                    source: visible && wallpaper.lunar ? WallpaperSource.poster : ""
                    Behavior on opacity {
                        enabled: !!orbit.item?.lunar
                        NumberAnimation { duration: Impulse.ms(220); easing.type: Easing.InOutSine }
                    }
                }

                property int workspaceIndex: (bgRoot.monitor?.activeWorkspace?.id ?? 1) - 1
                property real middleFraction: 0.5
                property real fraction: {
                    // 0 - start of the picture
                    // 1 - end of the picture
                    if (bgRoot.totalWorkspaces <= 1) {
                        return middleFraction;
                    }
                    return Math.max(0, Math.min(1, workspaceIndex / (bgRoot.totalWorkspaces - 1)));
                }

                property real usedFractionX: {
                    let usedFraction = middleFraction;
                    if (Config.options.background.parallax.enableWorkspace && !bgRoot.verticalParallax) {
                        usedFraction = fraction;
                    }
                    if (Config.options.background.parallax.enableSidebar) {
                        let sidebarFraction = bgRoot.parallaxRation / bgRoot.workspaceChunkSize / 2;
                        usedFraction += (sidebarFraction * GlobalStates.sidebarRightOpen - sidebarFraction * GlobalStates.sidebarLeftOpen);
                    }
                    return Math.max(0, Math.min(1, usedFraction));
                }
                property real usedFractionY: {
                    let usedFraction = middleFraction;
                    if (Config.options.background.parallax.enableWorkspace && bgRoot.verticalParallax) {
                        usedFraction = fraction;
                    }
                    return Math.max(0, Math.min(1, usedFraction));
                }

                x: {
                    if (lunar || bgRoot.screen.width > width) {
                        // Center the picture
                        return (bgRoot.screen.width - width) / 2;
                    }
                    return - bgRoot.parallaxTotalPixelsX * usedFractionX;
                }
                y: {
                    if (lunar || bgRoot.screen.height > height) {
                        // Center the picture
                        return (bgRoot.screen.height - height) / 2;
                    }
                    return - bgRoot.parallaxTotalPixelsY * usedFractionY;
                }

                Behavior on x {
                    enabled: !wallpaper.lunar
                    NumberAnimation {
                        duration: 600
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on y {
                    enabled: !wallpaper.lunar
                    NumberAnimation {
                        duration: 600
                        easing.type: Easing.OutCubic
                    }
                }
                // The Moon is projected in screen space. Use the same optical
                // axis and aspect ratio on the protected and desktop surfaces.
                width: lunar ? bgRoot.screen.width : bgRoot.scaledWallpaperWidth
                height: lunar ? bgRoot.screen.height : bgRoot.scaledWallpaperHeight
                StyledImage {
                    id: still
                    anchors.fill: parent
                    cache: false
                    source: bgRoot.wallpaperSafetyTriggered || wallpaper.live ? ""
                        : WallpaperSource.moon ? WallpaperSource.poster : bgRoot.activeWallpaperPath
                    fillMode: Image.PreserveAspectCrop
                    // Decoding above native resolution wastes a second, larger bitmap.
                    sourceSize: {
                        const dpr = (QsWindow.window as QsWindow)?.devicePixelRatio ?? 1;
                        const nat = bgRoot.wallpaperNativeSize;
                        const scale = Math.max(bgRoot.modelData.width / nat.width, bgRoot.modelData.height / nat.height) * bgRoot.parallaxRation;
                        return Qt.size(Math.min(nat.width, Math.ceil(nat.width * scale * dpr)),
                                       Math.min(nat.height, Math.ceil(nat.height * scale * dpr)));
                    }
                }
            }

            DesktopBoard {
                id: board
                anchors.fill: parent
                onWallpaperPressed: at => {
                    if (wallpaper.motion && orbit.item) orbit.item.ripple(at.x - wallpaper.x, at.y - wallpaper.y)
                }
                wallpaperItem: wallpaper.visible
                    && !bgRoot.wallpaperSafetyTriggered && !bgRoot.wallpaperIsVideo ? wallpaper : null
                output: bgRoot.modelData.name
                fullscreen: !!bgRoot.activeWorkspaceWithFullscreen
                visible: bgRoot.visible
                enabled: !GlobalStates.screenLocked
            }

            WidgetCanvas {
                id: widgetCanvas
                acceptedButtons: Qt.NoButton
                enabled: !bgRoot.editing && !GlobalStates.screenLocked
                width: parent.width
                height: parent.height
                readonly property real parallaxFactor: {
                    var f = Config.options.background.parallax.widgetsFactor;
                    return f / bgRoot.parallaxRation;
                }
                readonly property real baseWallpaperOffsetX: (bgRoot.screen.width - wallpaper.width) / 2
                readonly property real baseWallpaperOffsetY: (bgRoot.screen.height - wallpaper.height) / 2
                readonly property real wallpaperTotalOffsetX: wallpaper.x - baseWallpaperOffsetX
                readonly property real wallpaperTotalOffsetY: wallpaper.y - baseWallpaperOffsetY
                x: wallpaperTotalOffsetX * parallaxFactor
                y: wallpaperTotalOffsetY * parallaxFactor

                transitions: Transition {
                    PropertyAnimation {
                        properties: "width,height"
                        duration: Appearance.animation.elementMove.duration
                        easing.type: Appearance.animation.elementMove.type
                        easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
                    }
                    AnchorAnimation {
                        duration: Appearance.animation.elementMove.duration
                        easing.type: Appearance.animation.elementMove.type
                        easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
                    }
                }

                FadeLoader {
                    id: legacyWeatherLoader
                    transform: Translate { y: 14 * Math.pow(1 - GlobalStates.desktopReveal, 3) }
                    shown: Config.options.background.widgets.weather.enable
                    sourceComponent: WeatherWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                    }
                }

                FadeLoader {
                    id: legacyClockLoader
                    shown: Config.options.background.widgets.clock.enable && !Config.options.background.widgets.clock.showOnlyWhenLocked
                    sourceComponent: ClockWidget {
                        id: classicClock
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                        wallpaperSafetyTriggered: bgRoot.wallpaperSafetyTriggered
                        DesktopClockAction {
                            output: bgRoot.modelData.name
                            movable: classicClock.draggable
                        }
                    }
                }
            }
        }
    }
}
