.pragma library

// Calibration for Moon 2.6.563. The package numbers the five camera
// positions differently from the surface meshes. Keep this table in the
// same order as the imported charts. Angles are pitch, yaw, roll in degrees.
const sites = [
    [[-19.3, 76.43, -15.4], [187.9, 124.4, 180], [-.11, -.05, -15.92]],
    [[130.9, 118.2, -24.1], [159.3, 128.51, 180], [0, 0, -16.8]],
    [[-36.2, 38.3, -25.9], [147.7, 117.48, 180], [-.02, -.07, -16.63]],
    [[-57.3, 189.6, -94.5], [-2.7, 49.8, 0], [0, 0, -16.4]],
    [[7.1, -132.7, -21.18], [35.2, 45.64, 0], [0, 0, -15.07]]
]

// Three lighting setups, five different views of the terminator in each.
const views = [
    [117.9, 7.4, -27.9], [-172.2, 26, 18.7], [-165.7, -31.1, 58.9],
    [-158.5, 77, .5], [-106.3, 35.8, -13.4],
    [-25.6, -5.5, 123.7], [-53.2, 186.4, -43], [-97.1, 5.3, 126.4],
    [-49.8, -30.2, 121.8], [-81.3, 7.9, 135.7],
    [-167.9, 60.7, -23.09], [-59.8, -65.4, 61.8], [23.7, 61.3, 8.7],
    [45.5, -28.8, -73], [60.5, .9, -17.1]
]
const lights = [[-115.2, 98.1, 119.5], [37.9, 97.8, 0], [146.9, 85.5, 180]]

// Phase, lunar attitude and light. The roll of the light also matters
// when the camera crosses the terminator on the way out of AOD.
const phases = [
    [-100, [17.24, 99.89, -11.53], [0, -180, 0]],
    [-90, [17.24, 99.89, -11.53], [-5.5, -143, 180]],
    [-83.2, [17.24, 99.89, -11.53], [-9.6, -126.5, 0]],
    [-66.6, [16.61, 97.3, -11.53], [-9.6, -120.7, 0]],
    [-50, [15.62, 96.6, -11.53], [-9.6, -88.8, 0]],
    [-33.2, [13, 94.3, -11.53], [-9.6, -61.1, 0]],
    [-16.6, [11, 92.1, -11.53], [-9.6, -47.3, 0]],
    [0, [5.3, 90.2, -11.5], [0, 0, 0]],
    [16.6, [3.7, 85, -11.53], [-18.8, 38.05, 0]],
    [33.2, [-20.6, 79.8, -11.53], [-24.8, 49.5, 0]],
    [50, [-27, 69.3, -11.5], [-17.8, 90.2, 0]],
    [66.6, [-6.4, 98.2, 14.9], [-19.6, 114.2, 0]],
    [83.2, [-6, 76.6, .3], [-15.9, 129.08, 0]],
    [90, [7.9, 95.6, -4.3], [-4.4, 139.02, 0]],
    [100, [17.2, 99.89, -11.53], [4.6, 156.6, 0]]
]

function mix(a, b, t) {
    return a + (b - a) * t
}

// Unit quaternions in xyzw order. Filament uses Y-X-Z, not Qt's
// convention for Euler rotations. Compose once per shot, outside the shader.
function rotation(angles, drift = 0) {
    const k = Math.PI / 360
    const x = angles[0] * k, y = (angles[1] - drift) * k, z = angles[2] * k
    const cx = Math.cos(x), cy = Math.cos(y), cz = Math.cos(z)
    const sx = Math.sin(x), sy = Math.sin(y), sz = Math.sin(z)
    return Qt.vector4d(cy*sx*cz + sy*cx*sz, sy*cx*cz - cy*sx*sz,
                       cy*cx*sz - sy*sx*cz, cy*cx*cz + sy*sx*sz)
}

function arc(a, b, t) {
    let dot = a.x*b.x + a.y*b.y + a.z*b.z + a.w*b.w
    const sign = dot < 0 ? -1 : 1
    dot *= sign
    let u = 1 - t, v = t
    if (dot < .9995) {
        const angle = Math.acos(dot)
        const scale = 1 / Math.sin(angle)
        u = Math.sin(u * angle) * scale
        v = Math.sin(v * angle) * scale
    }
    v *= sign
    return Qt.vector4d(u*a.x + v*b.x, u*a.y + v*b.y, u*a.z + v*b.z, u*a.w + v*b.w).normalized()
}

function pose(x, y, center, spin, sun, fov, eye, craft = null) {
    return { x, y, center, spin, sun, fov, eye, craft }
}

function desktop(number) {
    const [spin, sun, p] = sites[number - 1] || sites[0]
    return pose(0, 0, Qt.vector3d(p[0], p[1], p[2]), rotation(spin), rotation(sun), 10, 22)
}

function nextShot(previous) {
    const n = views.length
    if (previous < 0) return Math.floor(Math.random() * n)
    return (previous + 1 + Math.floor(Math.random() * (n - 1))) % n
}

// Only the two left-hand compositions have room for the flyby.
// The offset belongs to this shot, and is shared across monitors.
function flyby(index) {
    if ((index >= 5 && index <= 9) || Math.random() >= 1/3) return null
    const jitter = () => (Math.random() - .5) * .1
    return Qt.vector3d(.8 + jitter(), -.74 + jitter(), -1.01 + jitter())
}

function lock(index, drift = 0, craft = null) {
    const group = Math.floor(index / 5)
    const center = group === 1 ? Qt.vector3d(.6, -.1, -13.3) : Qt.vector3d(-.7, .3, -15.3)
    const ship = craft ? { pos: craft, scale: 1, tile: 80 + 7.5*(1 - Math.cos(Math.PI*drift/3)) } : null
    return pose(1, 0, center, rotation(views[index], drift), rotation(lights[group]), 15, 22, ship)
}

function ambient(now) {
    // Mean synodic month since the January 2000 new moon. Sample only
    // when entering AOD, without an Android calendar service or idle timer.
    const cycles = (now - Date.UTC(2000, 0, 6, 18, 14)) / (86400000 * 29.530588853)
    const phase = 200 * (cycles - Math.floor(cycles)) - 100
    let i = 1
    while (phases[i][0] < phase) ++i
    const a = phases[i - 1], b = phases[i]
    const t = (phase - a[0]) / (b[0] - a[0])
    const angles = j => a[j].map((v, axis) => mix(v, b[j][axis], t))
    return pose(1, 1, Qt.vector3d(0, 0, 1.2), rotation(angles(1)), rotation(angles(2)), 18, 22)
}

// Damping 0.9, response 0.85. Stop at the first stationary point and
// normalize the 0.15% overshoot so the last frame really is the target.
const decay = .9 * 2 * Math.PI / .85
const rate = Math.sqrt(1 - .9*.9) * 2 * Math.PI / .85
const peak = Math.PI / rate
const height = 1 + Math.exp(-decay * peak)
function spring(t) {
    const u = t * peak
    return (1 - Math.exp(-decay*u) * (Math.cos(rate*u) + decay/rate * Math.sin(rate*u))) / height
}

function vector(a, b, f) {
    return Qt.vector3d(mix(a.x, b.x, f), mix(a.y, b.y, f), mix(a.z, b.z, f))
}

function spacecraft(a, b, t, home) {
    if (!a && !b) return null
    if (a && b) {
        // A reversal must not replay the entry waypoint.
        const f = spring(t)
        return { pos: vector(a.pos, b.pos, f), scale: mix(a.scale, b.scale, f),
            tile: mix(a.tile, b.tile, f) }
    }
    const far = { pos: Qt.vector3d(.55, .76, 1.747), scale: 0, tile: 0 }
    const key = { pos: Qt.vector3d(1.016, -1.087, .234), scale: .2, tile: 8 }
    // Approach in 100 + 1400 ms. Retract in 600 + 600 ms for home,
    // or 400 + 1100 ms for ambient. A reversal starts at the observed pose.
    const mid = b ? 100 : home ? 600 : 400
    const end = home ? 1200 : 1500
    const ms = t * 1500
    if (ms >= end) return b
    const first = ms < mid
    const u = first ? ms/mid : (ms - mid)/(end - mid)
    const f = !b ? spring(u) : first ? u*u : 1 - (1 - u) ** 1.3
    const start = first ? a ?? far : key
    const finish = first ? key : b ?? far
    return { pos: vector(start.pos, finish.pos, f), scale: mix(start.scale, finish.scale, f),
        tile: home && a ? a.tile : mix(start.tile, finish.tile, f) }
}

function sample(a, b, t, dolly) {
    if (t <= 0) return a
    if (t >= 1) return b
    // More screen area crosses the viewer on a wide display. Give the
    // closest part of the departure a little more time before the turn.
    const launch = (1 - a.x) * b.x
    const f = spring(t * (1 - .64 * launch * (1 - t) * (1 - t)))
    let eye = mix(a.eye, b.eye, f)
    let fov = mix(a.fov, b.fov, f)
    if (dolly) {
        // Only a lock → desktop flight pulls back. The eye and lens
        // run on their own 500 + 1000 ms timeline while the sphere turns.
        const away = t < 1/3
        const remaining = away ? 1 - 3*t : 1.5*(1 - t)
        // Round the change of direction over the first few frames of each leg.
        const u = (1 - remaining * remaining) * (1 - remaining ** 11)
        const weight = a.x - a.y
        const far = mix(a.eye, 27, weight)
        const wide = mix(a.fov, 14, weight)
        eye = away ? mix(a.eye, far, u) : mix(far, b.eye, u)
        fov = away ? mix(a.fov, wide, u) : mix(wide, b.fov, u)
    }
    const center = vector(a.center, b.center, f)
    return pose(mix(a.x, b.x, f), mix(a.y, b.y, f), center,
                arc(a.spin, b.spin, f), arc(a.sun, b.sun, f), fov, eye,
                spacecraft(a.craft, b.craft, t, !b.x))
}
