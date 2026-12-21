pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.background.desktop

// Recreate public dials in place while the wallpaper moves underneath.
// Never load a widget by a path supplied by desktop state. Personal panels
// contribute just their geometry and a crop of the lock wallpaper.
Item {
    id: root
    required property var parts
    required property real level
    required property Item wallpaper
    enabled: false

    Gradient {
        id: windowTint
        GradientStop { position: 0; color: Impulse.dark ? "#f32b3037" : "#eed3d3d4" }
        GradientStop { position: 0.58; color: Impulse.dark ? "#df1e2128" : "#dbbfc3c7" }
        GradientStop { position: 1; color: Impulse.dark ? "#ee171a20" : "#efdee0e2" }
    }
    Repeater {
        model: root.parts
        delegate: Item {
            id: part
            required property var modelData
            readonly property var box: modelData.box
            readonly property bool bar: modelData.kind === "bar"
            readonly property bool application: modelData.kind === "window"
            readonly property real heightFraction: (box.y + box.h / 2) / Math.max(1, root.height)
            readonly property real delay: bar ? 0 : application ? 0.04 : 0.06 + 0.16 * heightFraction
            readonly property real distance: application ? 1 - opacity : Math.pow(1 - opacity, 2)
            readonly property real shift: bar ? 14 * modelData.edge * distance
                : application ? (0.5 - heightFraction) * 38 * distance : 18 * distance
            x: box.x + (modelData.vertical ? shift : 0)
            y: box.y + (modelData.vertical ? 0 : shift)
            z: bar ? 2 : application ? 1 : 0
            scale: application ? 1 - 0.065 * distance : 1
            width: box.w
            height: box.h
            opacity: Impulse.phase(root.level, delay, application ? 1 : delay + 0.78)
            visible: opacity > 0
            layer.enabled: !bar && !application && visible && opacity < 1

            Loader {
                anchors.fill: parent
                active: part.visible && !part.application && !!root.wallpaper && !part.bar && part.modelData.blur > 0 && part.modelData.alpha < 100
                sourceComponent: WidgetBackdrop {
                    wallpaper: root.wallpaper
                    strength: part.modelData.blur
                    cornerRadius: card.radius
                    origin: Qt.point(part.box.x, part.box.y)
                }
            }
            Rectangle {
                id: card
                anchors.fill: parent
                color: part.application ? "transparent" : Qt.alpha(part.modelData.fill, part.modelData.alpha / 100)
                // A translucent shell follows the real bounds as the scene
                // recedes. Never freeze the application or copy its pixels.
                gradient: part.application ? windowTint : null
                radius: part.application ? (part.modelData.full ? 0 : Impulse.panelRadius) + 16 * part.distance
                    : Math.min(part.modelData.radius, width / 2, height / 2)
                border.width: (part.bar || part.application) && radius > 0 ? 1 : 0
                border.color: Qt.alpha(Impulse.ink, 0.07)
            }
            Loader {
                anchors.fill: parent
                active: part.visible && !part.application
                sourceComponent: {
                    switch (part.modelData.kind) {
                    case "battery": return battery
                    case "resources": return resources
                    case "calendar": return calendar
                    case "bar": return part.modelData.glyphs ? readouts : null
                    default: return null
                    }
                }
            }
            Component {
                id: resources
                DeskResources {
                    editing: false
                    settings: part.modelData.settings
                    cardOpacity: part.modelData.alpha
                }
            }
            Component { id: battery; DeskBattery { editing: false; settings: part.modelData.settings } }
            Component { id: calendar; DeskCalendar { editing: false; settings: part.modelData.settings } }
            Component {
                id: readouts
                Item {
                    clip: true
                    opacity: Impulse.phase(root.level, 0.28, 1)
                    ImpulseMark {
                        visible: part.modelData.mark
                        anchors.verticalCenter: parent.verticalCenter
                        x: Impulse.controlInset + (Impulse.compactHeight - width) / 2
                    }
                    Repeater {
                        model: part.modelData.glyphs
                        delegate: Text {
                            required property var modelData
                            x: modelData.x
                            y: modelData.y
                            width: modelData.w
                            height: modelData.h
                            textFormat: Text.PlainText
                            renderType: Text.NativeRendering
                            text: modelData.label
                            color: modelData.color
                            font: modelData.font
                            horizontalAlignment: modelData.horizontal
                            verticalAlignment: modelData.vertical
                        }
                    }
                }
            }
        }
    }
}
