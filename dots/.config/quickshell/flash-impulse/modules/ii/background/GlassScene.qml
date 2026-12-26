pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D

Rectangle {
    id: root
    required property Item shot
    readonly property bool cool: shot.site === 2
    readonly property var keys: shot.keys
    readonly property real phase: Math.max(0, Math.min(keys[59], 1))
    readonly property real backlight: Math.min(1, phase * 2)
    readonly property vector4d light: shot.vector(shot.dark ? 52 : 48)
    readonly property vector3d glass: shot.triple(shot.dark ? 60 : 56)
    readonly property vector3d plastic: shot.triple(shot.dark ? 68 : 64)
    readonly property color pigment: shot.dark ? (cool ? "#111a36" : "#270d1d")
        : (cool ? "#a9d8fa" : "#ffece6")
    color: Qt.rgba(pigment.r * backlight, pigment.g * backlight, pigment.b * backlight, 1)

    View3D {
        anchors.fill: parent
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: root.shot.software ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
            tonemapMode: SceneEnvironment.TonemapModeNone
        }
        PerspectiveCamera {
            // Unity has a 0.1 scale on the root. CameraCtrl follows the
            // animated centre without zooming when its Z coordinate moves.
            z: 100
            clipNear: 70
            clipFar: 200
            fieldOfView: root.shot.lens
            fieldOfViewOrientation: root.width > root.height ? PerspectiveCamera.Horizontal : PerspectiveCamera.Vertical
            eulerRotation: Qt.vector3d(-root.shot.pointer.y * 1.1, root.shot.pointer.x * -1.7, root.shot.roll * 90)
        }
        Texture {
            id: reflections
            source: root.shot.base + "glass-" + root.shot.site + "-" + (root.shot.dark ? "dark" : "light") + ".png"
            generateMipmaps: true
            mipFilter: Texture.Linear
        }
        Repeater3D {
            model: 6
            delegate: Model {
                id: disc
                required property int index
                readonly property bool pane: index === 1 || index === 4
                readonly property int start: 8 * index
                readonly property vector4d cylinder: root.shot.vector(start)
                readonly property vector4d axis: root.shot.vector(start + 4)
                readonly property int offset: index === 1 ? 72 : 84
                source: root.shot.base + "disc-" + (index + 1) + ".mesh"
                visible: cylinder.w > .0005
                position: Qt.vector3d(cylinder.x, cylinder.y, -cylinder.z)
                scale: Qt.vector3d(cylinder.w, axis.w, cylinder.w)
                rotation: {
                    // Shortest rotation taking local +Y onto this cylinder's
                    // animated axis. The caps are symmetric about that axis.
                    const w = Math.hypot(axis.x, axis.y, axis.z) + axis.y
                    const norm = Math.hypot(w, axis.z, axis.x)
                    return norm > .00001 ? Qt.quaternion(w/norm, -axis.z/norm, 0, -axis.x/norm)
                        : Qt.quaternion(0, 1, 0, 0)
                }
                materials: CustomMaterial {
                    shadingMode: CustomMaterial.Unshaded
                    vertexShader: Qt.resolvedUrl("materials/model.vert")
                    property vector4d lamp: root.light
                    property vector3d weights: disc.pane ? root.glass : root.plastic
                    property real night: root.shot.dark ? 1 : 0
                    property real blue: root.cool ? 1 : 0
                    property real violet: disc.index === 3 ? 1 : 0
                    property real face: disc.index === 4 ? 1 : 0
                    property vector4d atlasAod: root.shot.vector(disc.offset)
                    property vector4d atlasLock: root.shot.vector(disc.offset + 4)
                    property vector4d atlasHome: root.shot.vector(disc.offset + 8)
                    property TextureInput atlas: TextureInput { texture: reflections }
                    sourceBlend: disc.pane ? CustomMaterial.SrcAlpha : CustomMaterial.NoBlend
                    destinationBlend: disc.pane ? CustomMaterial.OneMinusSrcAlpha : CustomMaterial.NoBlend
                    fragmentShader: Qt.resolvedUrl(disc.pane ? "materials/glass.frag" : "materials/subsurface.frag")
                }
            }
        }
    }
}
