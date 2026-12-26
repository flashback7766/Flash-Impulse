pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D

// The landscape is a child of the planet camera, not a section of the
// sphere. Its scale, the switch to the local layer and the opacity of the
// intermediate quad are separate channels in the Android player.
View3D {
    id: root
    required property Item shot
    readonly property var keys: shot.keys
    readonly property bool earth: shot.motion.kind === "earth"
    readonly property real sizeFactor: Math.max(.0001, keys[17])
    readonly property var origin: shot.motion.land
    // Each immutable scene owns one image per mesh. Wait for all of them
    // before exchanging the poster or starting the departure.
    readonly property int pieces: earth ? Math.max(1, shot.site - 2) : 1
    property int loaded: 0
    property bool failed: false
    readonly property bool ready: loaded === pieces
    // A wide viewport exposes terrain beyond the original phone mask.
    // Reveal those edges with the same alpha as the departing chart.
    // Keep the view renderable while approaching. At zero item opacity
    // Quick 3D defers uploading the land textures until the landing itself.
    readonly property bool approaching: keys[18] < keys[19]
    opacity: approaching ? 1 : Math.max(0, Math.min(1, 1 - keys[16]))
    environment: SceneEnvironment {
        backgroundMode: SceneEnvironment.Transparent
        tonemapMode: SceneEnvironment.TonemapModeNone
    }
    PerspectiveCamera {
        fieldOfViewOrientation: root.width > root.height ? PerspectiveCamera.Horizontal : PerspectiveCamera.Vertical
        fieldOfView: 360 / Math.PI * Math.atan(root.shot.tangent)
        clipNear: .04
        clipFar: 80
    }
    Node {
        eulerRotation.z: root.shot.landscapeRoll
        Node {
            position: Qt.vector3d(root.origin[0], root.origin[1], -root.origin[2])
            scale: Qt.vector3d(root.sizeFactor, root.sizeFactor, root.sizeFactor)
            rotation: {
                const p = root.shot.pointer
                const x = 1.5 * p.y * Math.PI / 360, y = -2 * p.x * Math.PI / 360
                return Qt.quaternion(Math.cos(y)*Math.cos(x), Math.cos(y)*Math.sin(x),
                    Math.sin(y)*Math.cos(x), -Math.sin(y)*Math.sin(x)).times(root.shot.incline)
            }
            Repeater3D {
                model: root.pieces
                delegate: Model {
                    id: land
                    required property int index
                    readonly property string path: root.shot.base + "land-" + root.shot.site + "-" + index
                    source: path + ".mesh"
                    materials: CustomMaterial {
                        shadingMode: CustomMaterial.Unshaded
                        cullMode: Material.NoCulling
                        vertexShader: Qt.resolvedUrl("materials/model.vert")
                        fragmentShader: Qt.resolvedUrl("materials/terrain.frag")
                        property bool hideLand: root.approaching
                        property TextureInput surface: TextureInput {
                            texture: Texture {
                                sourceItem: Image {
                                    source: land.path + (root.shot.dark ? "-dark.jpg" : "-light.jpg")
                                    asynchronous: true
                                    mipmap: true
                                    onStatusChanged: {
                                        if (status === Image.Ready) root.loaded++
                                        if (status === Image.Error) root.failed = true
                                    }
                                }
                                tilingModeHorizontal: Texture.ClampToEdge
                                tilingModeVertical: Texture.ClampToEdge
                                generateMipmaps: true
                                mipFilter: Texture.Linear
                                minFilter: Texture.Linear
                                magFilter: Texture.Linear
                            }
                        }
                    }
                }
            }
        }
    }
}
