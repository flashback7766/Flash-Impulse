pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D

Item {
    id: root
    required property Item shot
    readonly property var keys: shot.keys
    readonly property vector3d eye: Qt.vector3d(keys[0], keys[1], -keys[2])
    readonly property vector3d target: Qt.vector3d(keys[3], keys[4], -keys[5])
    readonly property real shade: Math.max(0, Math.min(1, keys[6] * 2))
    readonly property var sheets: shot.motion.clouds?.[shot.site - 1] ?? []
    // Controller's timeRemap collapses the nine clock slots to seven
    // texture sets. The 06:00 and 18:00 slots share their neighbours.
    readonly property vector4d occlusion: [
        Qt.vector4d(.275,.2,.204,.204), Qt.vector4d(.275,.154,.039,.384),
        Qt.vector4d(.040,.204,.274,.204), Qt.vector4d(.275,.039,.043,.204),
        Qt.vector4d(.275,.039,.043,.204), Qt.vector4d(.292,.214,.285,.204),
        Qt.vector4d(.517,.639,.708,.824)
    ][shot.site - 1]
    readonly property vector4d response: Qt.vector4d(
        [1.60,1.11,1.11,1.11,1.60,1.80,1][shot.site - 1], shot.site === 7 ? 1 : 1.54,
        .2, shot.site === 2 ? 1 : 0)

    Rectangle { anchors.fill: parent; color: "black" }
    Image {
        anchors.fill: parent
        source: root.shot.base + "sky-" + root.shot.site + ".jpg"
        opacity: 1 - root.shade
        fillMode: Image.PreserveAspectCrop
        mipmap: true
        scale: 1.05
    }
    component CloudSheet: Texture {
        required property int number
        // Share an already active atlas for unused texture units.
        source: root.sheets.length ? root.shot.base + "sheet-"
            + (root.sheets.includes(number) ? number : root.sheets[0]) + ".png" : ""
        generateMipmaps: true
        mipFilter: Texture.Linear
    }
    View3D {
        anchors.fill: parent
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: root.shot.software ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.Medium
            tonemapMode: SceneEnvironment.TonemapModeNone
        }
        Node { id: goal; position: root.target }
        PerspectiveCamera {
            position: root.eye
            lookAtNode: goal
            fieldOfView: root.shot.lens
            clipNear: .3
            clipFar: 2000
        }
        Node {
            eulerRotation.y: (root.shot.motion.follow ? 8.52 : 9.21) + root.shot.pointer.x * 3 * root.keys[9]
            y: (root.height * Screen.devicePixelRatio > 3000 ? .5 :
                root.height * Screen.devicePixelRatio > 2600 ? 1.5 : -1) * (1 - root.keys[8])
            Repeater3D {
                model: 2
                delegate: Model {
                    id: ridge
                    required property int index
                    source: root.shot.base + "ridge-" + index + ".mesh"
                    materials: CustomMaterial {
                        shadingMode: CustomMaterial.Unshaded
                        vertexShader: Qt.resolvedUrl("materials/model.vert")
                        cullMode: Material.NoCulling
                        property real darkState: root.shade
                        property vector4d ambientTint: root.occlusion
                        property vector4d response: root.response
                        property TextureInput occlusionMap: TextureInput {
                            texture: Texture {
                                source: root.shot.base + (ridge.index ? "core-mask.png" : "center-mask.png")
                                generateMipmaps: true
                                mipFilter: Texture.Linear
                            }
                        }
                        property TextureInput surface: TextureInput {
                            texture: Texture {
                                source: root.shot.base + (ridge.index ? "core-" : "center-") + root.shot.site + ".jpg"
                                generateMipmaps: true
                                mipFilter: Texture.Linear
                            }
                        }
                        fragmentShader: Qt.resolvedUrl("materials/summit.frag")
                    }
                }
            }
            Model {
                // Keep the atlas bindings alive through AOD. Recreating
                // them while the camera is moving stalls the render thread.
                visible: root.sheets.length > 0
                source: root.sheets.length ? root.shot.base + "clouds-" + root.shot.site + ".mesh" : ""
                materials: CustomMaterial {
                    shadingMode: CustomMaterial.Unshaded
                    cullMode: Material.NoCulling
                    sourceBlend: CustomMaterial.SrcAlpha
                    destinationBlend: CustomMaterial.OneMinusSrcAlpha
                    vertexShader: Qt.resolvedUrl("materials/cloud.vert")
                    fragmentShader: Qt.resolvedUrl("materials/cloud.frag")
                    property real seconds: root.shot.effectTime
                    property real visibility: 1 - root.shade
                    property TextureInput gradientMap: TextureInput {
                        texture: Texture {
                            source: root.sheets.length ? root.shot.base + "clouds-" + root.shot.site + ".png" : ""
                            tilingModeHorizontal: Texture.ClampToEdge
                            tilingModeVertical: Texture.ClampToEdge
                        }
                    }
                    property TextureInput sheetOne: TextureInput { texture: CloudSheet { number: 1 } }
                    property TextureInput sheetThree: TextureInput { texture: CloudSheet { number: 3 } }
                    property TextureInput sheetFour: TextureInput { texture: CloudSheet { number: 4 } }
                    property TextureInput sheetFive: TextureInput { texture: CloudSheet { number: 5 } }
                }
            }
        }
    }
}
