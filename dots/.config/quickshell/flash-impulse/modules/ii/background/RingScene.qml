pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D

// EffectLoc1 and EffectLoc2 are in the same local coordinate system as
// the ring shader. Project their stones with that frame's actual basis.
View3D {
    id: root
    required property Item shot
    readonly property vector3d eye: shot.triple(0)
    readonly property vector3d rightAxis: shot.triple(3).normalized()
    readonly property vector3d up: shot.triple(6).normalized()
    readonly property vector3d forward: shot.triple(9).normalized()
    readonly property real strength: Math.max(0, Math.min(1, shot.keys[23]))
    // Fade the composited layer as a unit so the stones keep their depth
    // order. Keep the pipeline warm behind the orbital view.
    opacity: strength
    environment: SceneEnvironment {
        backgroundMode: SceneEnvironment.Transparent
        tonemapMode: SceneEnvironment.TonemapModeNone
        antialiasingMode: root.shot.software ? SceneEnvironment.NoAA : SceneEnvironment.MSAA
        antialiasingQuality: SceneEnvironment.Medium
    }
    PerspectiveCamera {
        fieldOfView: root.shot.lens
        clipNear: .001
        clipFar: 100
        frustumCullingEnabled: false
    }

    component Projected: CustomMaterial {
        shadingMode: CustomMaterial.Unshaded
        cullMode: Material.NoCulling
        property vector3d cameraEye: root.eye
        property vector3d cameraRight: root.rightAxis
        property vector3d cameraUp: root.up
        property vector3d cameraForward: root.forward
        property vector3d sun: root.shot.triple(12)
        property real layerAlpha: root.strength
        property vector2d offset: root.shot.pointer.times(.01 * root.strength)
        property real seconds: root.shot.dustTime
    }
    Model {
        source: root.shot.base + "rock-" + root.shot.motion.effect + ".mesh"
        materials: Projected {
            vertexShader: Qt.resolvedUrl("materials/stone.vert")
            fragmentShader: Qt.resolvedUrl("materials/stone.frag")
            property TextureInput surface: TextureInput {
                texture: Texture {
                    source: root.shot.base + "rock.jpg"
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
            }
            property TextureInput reliefMap: TextureInput {
                texture: Texture {
                    source: root.shot.base + "rock-normal.jpg"
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
            }
        }
    }
    Model {
        source: root.shot.base + "dust-" + root.shot.motion.effect + ".mesh"
        materials: Projected {
            sourceBlend: CustomMaterial.SrcAlpha
            destinationBlend: CustomMaterial.OneMinusSrcAlpha
            vertexShader: Qt.resolvedUrl("materials/dust.vert")
            fragmentShader: Qt.resolvedUrl("materials/dust.frag")
            property TextureInput sheet: TextureInput {
                texture: Texture {
                    source: root.shot.base + "dust.png"
                    generateMipmaps: true
                    mipFilter: Texture.Linear
                }
            }
        }
    }
}
