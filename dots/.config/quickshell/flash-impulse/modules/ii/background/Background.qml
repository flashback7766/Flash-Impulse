pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas
import qs.modules.common.functions as CF
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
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
        visible: GlobalStates.screenLocked || (!(activeWorkspaceWithFullscreen != undefined)) || !Config?.options.background.hideWhenFullscreen

        // Workspaces
        property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        property list<var> relevantWindows: HyprlandData.windowList.filter(win => win.monitor == monitor?.id && win.workspace.id >= 0).sort((a, b) => a.workspace.id - b.workspace.id)
        property int firstWorkspaceId: relevantWindows[0]?.workspace.id || 1
        property int lastWorkspaceId: relevantWindows[relevantWindows.length - 1]?.workspace.id || 10
        property int workspaceChunkSize: Config?.options.bar.workspaces.shown ?? 10
        property int totalWorkspaces: Math.ceil(lastWorkspaceId / workspaceChunkSize) * workspaceChunkSize
        // Wallpaper
        property bool wallpaperIsVideo: Config.options.background.wallpaperPath.endsWith(".mp4") || Config.options.background.wallpaperPath.endsWith(".webm") || Config.options.background.wallpaperPath.endsWith(".mkv") || Config.options.background.wallpaperPath.endsWith(".avi") || Config.options.background.wallpaperPath.endsWith(".mov")
        property string wallpaperPath: wallpaperIsVideo ? Config.options.background.thumbnailPath : Config.options.background.wallpaperPath
        property bool wallpaperSafetyTriggered: {
            const enabled = Config.options.workSafety.enable.wallpaper;
            // During sizing the previous image can still be on screen.
            const keywords = Config.options.workSafety.triggerCondition.fileKeywords;
            const sensitiveWallpaper = CF.StringUtils.stringListContainsSubstring(wallpaperPath.toLowerCase(), keywords)
                || (activeWallpaperPath !== wallpaperPath && CF.StringUtils.stringListContainsSubstring(activeWallpaperPath.toLowerCase(), keywords));
            const sensitiveNetwork = (CF.StringUtils.stringListContainsSubstring(Network.networkName.toLowerCase(), Config.options.workSafety.triggerCondition.networkNameKeywords));
            return enabled && sensitiveWallpaper && sensitiveNetwork;
        }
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
        // Colors
        property bool shouldBlur: (GlobalStates.screenLocked && Config.options.lock.blur.enable)
        property color dominantColor: Appearance.colors.colPrimary // Default, to be changed
        property bool dominantColorIsDark: dominantColor.hslLightness < 0.5
        property color colText: {
            if (wallpaperSafetyTriggered)
                return CF.ColorUtils.mix(Appearance.colors.colOnLayer0, Appearance.colors.colPrimary, 0.75);
            return (GlobalStates.screenLocked && shouldBlur) ? Appearance.colors.colOnLayer0 : CF.ColorUtils.colorWithLightness(Appearance.colors.colPrimary, (dominantColorIsDark ? 0.8 : 0.12));
        }
        Behavior on colText {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        readonly property bool editing: GlobalStates.desktopEditor === modelData.name && !GlobalStates.screenLocked
        WlrLayershell.keyboardFocus: !GlobalStates.screenLocked && (editing || board.acceptsKeyboard)
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        onVisibleChanged: if (!visible && editing) GlobalStates.desktopEditor = ""
        Connections {
            target: GlobalStates
            function onScreenLockedChanged() {
                if (GlobalStates.screenLocked) GlobalStates.desktopEditor = ""
            }
        }

        // Layer props
        screen: modelData
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: (GlobalStates.screenLocked && !scaleAnim.running) ? WlrLayer.Overlay : WlrLayer.Bottom
        // WlrLayershell.layer: WlrLayer.Bottom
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
        readonly property var legacyClockBox: {
            if (!bgRoot.visible || bgRoot.editing || GlobalStates.screenLocked || !!bgRoot.activeWorkspaceWithFullscreen)
                return null
            const cfg = Config.options.background.widgets.clock
            if (!cfg.enable || cfg.showOnlyWhenLocked) return null
            const item = legacyClockLoader.item
            if (!legacyClockLoader.shown || !legacyClockLoader.visible || legacyClockLoader.opacity <= 0
                    || !item || !item.visible || item.opacity <= 0 || item.width <= 0 || item.height <= 0)
                return null
            const box = {
                x: widgetCanvas.x + legacyClockLoader.x + item.x,
                y: widgetCanvas.y + legacyClockLoader.y + item.y,
                w: item.width,
                h: item.height
            }
            if ((legacyWeatherBox && board.rectsOverlap(box, legacyWeatherBox)) || board.overlapsWidget(box, -1))
                return null
            const hasDate = item.clockStyle === "digital" ? cfg.digital.showDate
                : cfg.cookie.dateInClock && cfg.cookie.dateStyle !== "hide"
            return { x: box.x, y: box.y, w: box.w, h: box.h, date: hasDate }
        }
        readonly property var desktopClockBox: {
            if (!bgRoot.visible || bgRoot.editing || GlobalStates.screenLocked || !!bgRoot.activeWorkspaceWithFullscreen)
                return null
            if (board.legacyClock) return legacyClockBox
            const box = board.clockBox
            if (!box || (legacyWeatherBox && board.rectsOverlap(box, legacyWeatherBox))) return null
            return box
        }
        onDesktopClockBoxChanged: DesktopClocks.report(bgRoot.modelData?.name, desktopClockBox)

        Component.onCompleted: {
            if (bgRoot.wallpaperPath !== "" && getWallpaperSizeProc.path !== bgRoot.wallpaperPath)
                bgRoot.updateZoomScale();
            DesktopClocks.report(bgRoot.modelData?.name, bgRoot.desktopClockBox);
        }
        Component.onDestruction: DesktopClocks.report(bgRoot.modelData?.name, null)

        onWallpaperPathChanged: {
            bgRoot.updateZoomScale();
            // Clock position gets updated after zoom scale is updated
        }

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

            // Wallpaper
            StyledImage {
                id: wallpaper
                visible: opacity > 0 && !blurLoader.active
                opacity: (status === Image.Ready && !bgRoot.wallpaperIsVideo) ? 1 : 0
                cache: false
                smooth: false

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
                    if (bgRoot.screen.width > width) {
                        // Center the picture
                        return (bgRoot.screen.width - width) / 2;
                    }
                    return - bgRoot.parallaxTotalPixelsX * usedFractionX;
                }
                y: {
                    if (bgRoot.screen.height > height) {
                        // Center the picture
                        return (bgRoot.screen.height - height) / 2;
                    }
                    return - bgRoot.parallaxTotalPixelsY * usedFractionY;
                }

                source: bgRoot.wallpaperSafetyTriggered ? "" : bgRoot.activeWallpaperPath
                fillMode: Image.PreserveAspectCrop
                Behavior on x {
                    NumberAnimation {
                        duration: 600
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: 600
                        easing.type: Easing.OutCubic
                    }
                }
                width: bgRoot.scaledWallpaperWidth
                height: bgRoot.scaledWallpaperHeight
                // Decoding above native resolution wastes a second, larger bitmap.
                sourceSize: {
                    const dpr = (QsWindow.window as QsWindow)?.devicePixelRatio ?? 1;
                    const nat = bgRoot.wallpaperNativeSize;
                    const scale = Math.max(bgRoot.modelData.width / nat.width, bgRoot.modelData.height / nat.height) * bgRoot.parallaxRation;
                    return Qt.size(Math.min(nat.width, Math.ceil(nat.width * scale * dpr)),
                                   Math.min(nat.height, Math.ceil(nat.height * scale * dpr)));
                }
            }

            Loader {
                id: blurLoader
                active: Config.options.lock.blur.enable && (GlobalStates.screenLocked || scaleAnim.running)
                anchors.fill: wallpaper
                scale: GlobalStates.screenLocked ? Config.options.lock.blur.extraZoom : 1
                Behavior on scale {
                    NumberAnimation {
                        id: scaleAnim
                        duration: 400
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.animationCurves.expressiveDefaultSpatial
                    }
                }
                sourceComponent: GaussianBlur {
                    source: wallpaper
                    radius: GlobalStates.screenLocked ? Config.options.lock.blur.radius : 0
                    samples: radius * 2 + 1

                    Rectangle {
                        opacity: GlobalStates.screenLocked ? 1 : 0
                        anchors.fill: parent
                        color: CF.ColorUtils.transparentize(Appearance.colors.colLayer0, 0.7)
                    }
                }
            }

            DesktopBoard {
                id: board
                anchors.fill: parent
                wallpaperItem: wallpaper.visible && wallpaper.status === Image.Ready
                    && !bgRoot.wallpaperSafetyTriggered && !bgRoot.wallpaperIsVideo ? wallpaper : null
                output: bgRoot.modelData.name
                fullscreen: !!bgRoot.activeWorkspaceWithFullscreen
                visible: !GlobalStates.screenLocked && bgRoot.visible
            }

            WidgetCanvas {
                id: widgetCanvas
                acceptedButtons: Qt.NoButton
                enabled: !bgRoot.editing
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
                readonly property bool locked: GlobalStates.screenLocked
                x: wallpaperTotalOffsetX * parallaxFactor * !locked
                y: wallpaperTotalOffsetY * parallaxFactor * !locked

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
                    shown: Config.options.background.widgets.clock.enable
                    sourceComponent: ClockWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                        wallpaperSafetyTriggered: bgRoot.wallpaperSafetyTriggered
                    }
                }
            }
        }
    }
}
