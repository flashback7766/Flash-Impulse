.pragma library

const counts = { earth: 5, mars: 5, moon: 5, saturn: 6, geometry: 2, snowmountain: 7 }

function library(text) {
    try {
        const index = JSON.parse(text)
        if (index.version !== 1 || !Array.isArray(index.packs)) return []
        const seen = new Set()
        return index.packs.filter(p => {
            if (!p || typeof p.key !== "string"
                || !/^(earth|mars|moon|saturn|geometry|snowmountain)-[0-9a-f]{12}$/.test(p.key)
                || p.family !== p.key.split("-")[0]
                || (counts[p.family] !== p.count && !(p.family === "saturn" && p.count === 3))
                || !Array.isArray(p.builds) || !p.builds.length
                || !p.builds.every(v => typeof v === "string" && /^[A-Za-z0-9 .-]{1,48}$/.test(v))
                || seen.has(p.key)) return false
            seen.add(p.key)
            return true
        })
    } catch (_) { return [] }
}

function choice(packs, value) {
    const [key, number] = value.split(":")
    if (!/^[0-7]$/.test(number) || key + ":" + number !== value) return null
    const pack = packs.find(p => p.key === key && p.family !== "moon")
    const site = Number(number)
    if (!pack || site > pack.count || (site === 0 && pack.family !== "snowmountain")) return null
    return { pack, site }
}

function mountainPhase(date) {
    const minute = date.getHours() * 60 + date.getMinutes()
    if (minute < 300 || minute >= 1200) return 7
    if (minute < 480) return 1
    if (minute < 720) return 2
    if (minute < 1020) return 3
    if (minute < 1120) return 4
    return minute < 1160 ? 5 : 6
}

const directions = ["home2lock", "home2aod", "lock2home", "lock2aod", "aod2lock", "aod2home"]

function tracks(text, family) {
    try {
        const source = JSON.parse(text)
        // Libraries generated before controller import stored only the
        // cylinders or two normalised Mountain weights. Keep them readable.
        const legacy = source.format === undefined
        const kind = family === 48 ? "geometry" : family === 2 ? "snowmountain" : family
        const strides = legacy ? { geometry: 48, snowmountain: 2 }
            : { geometry: 96, snowmountain: 10, earth: 24, mars: 24, saturn: 24 }
        const size = strides[kind]
        if (!size) return null
        if (!legacy && (source.format !== 2 || source.kind !== kind
                || !Number.isFinite(source.fov) || source.fov < 5 || source.fov > 110
                || (source.follow !== undefined && (kind !== "snowmountain" || source.follow !== 2.5))))
            return null
        const planet = kind === "earth" || kind === "mars"
        if (planet
                && (!Array.isArray(source.land) || source.land.length !== 12
                    || !source.land.every(x => Number.isFinite(x) && Math.abs(x) < 100)
                    || source.land[2] <= 0 || !Number.isFinite(source.spin)
                    || source.spin <= 0 || source.spin > 30
                    || !Number.isFinite(source.tilt) || Math.abs(source.tilt) > 90
                    || !Number.isFinite(source.arc) || Math.abs(source.arc) > 10
                    || typeof source.filament !== "boolean")) return null
        if (source.ground !== undefined && (!planet || !Array.isArray(source.ground)
                || source.ground.length !== 4 || !source.ground.every(Number.isFinite)
                || Math.abs(Math.hypot(...source.ground.slice(0, 3)) - 1) > .001
                || source.ground[3] <= 0 || source.ground[3] > 45)) return null
        if (kind === "saturn" && (!Array.isArray(source.sphere) || source.sphere.length !== 9
                || !source.sphere.every(x => Number.isFinite(x) && Math.abs(x) <= 1))) return null
        if (kind === "saturn" && (![1,2].includes(source.effect) || !Array.isArray(source.sky)
                || source.sky.length !== 3 || !source.sky.every(x => Number.isFinite(x) && x >= 0 && x < 10)))
            return null
        if (source.starSize !== undefined) {
            if (planet) {
                if (source.filament ? (kind !== "earth" || source.starSize !== 0)
                    : (source.starSize !== 2048 || !Array.isArray(source.sky) || source.sky.length !== 3
                        || !source.sky.every(x => Number.isFinite(x) && x > 0 && x <= 180)
                        || source.sky[0] > 1 || source.sky[2] > source.sky[1])) return null
            } else if (kind !== "saturn" || source.starSize !== 4096) return null
        }
        if (source.clouds && (kind !== "snowmountain" || !Array.isArray(source.clouds)
                || source.clouds.length !== 7 || !source.clouds.every(ids => Array.isArray(ids)
                    && ids.length > 0 && ids.length <= 4 && ids.every(i => [1,3,4,5].includes(i))))) return null
        if (planet || kind === "saturn") {
            for (const state of ["aod", "lock", "home"]) {
                const pose = source.light[state]
                if (!Array.isArray(pose) || pose.length !== 14 ||
                        !pose.every(x => Number.isFinite(x) && Math.abs(x) < 720)) return null
            }
        }
        const loops = !legacy && kind === "geometry"
        for (const key of loops ? directions.concat(["aod", "lock", "home"]) : directions) {
            const clip = source[key]
            if (!legacy && (!Number.isInteger(source.ms[key]) || source.ms[key] < 50 || source.ms[key] > 15000))
                return null
            if (!Array.isArray(clip) || (legacy ? clip.length !== 61
                    : source.follow ? clip.length !== 2 : clip.length < 2 || clip.length > 601)
                || !clip.every(row => Array.isArray(row) && row.length === size
                    && row.every(x => Number.isFinite(x) && (size === 2 ? x >= 0 && x <= 1 : Math.abs(x) < 5000))))
                return null
        }
        return source
    } catch (_) { return null }
}

// Play in clip time. Cubic reconstruction is only between consecutive
// authored samples. Preserve every key, including non-monotonic motion.
function sample(keys, u, previous, correction) {
    const last = keys.length - 1
    if (u >= 1) return keys[last]
    if (u <= 0) return previous ?? keys[0]
    const pos = u * last, j = Math.floor(pos), t = pos - j
    const a = keys[Math.max(j - 1, 0)], b = keys[j], c = keys[j + 1], d = keys[Math.min(j + 2, last)]
    const p = .5 * t * (1 - t), s = t * t * (3 - 2 * t)
    const row = new Array(b.length)
    const carry = correction > 0 && previous?.length === b.length
    for (let i = 0; i < b.length; ++i) {
        const v = last === 1 ? b[i] + t * (c[i] - b[i])
            : b[i] + s * (c[i] - b[i]) + p * ((1 - t) * (c[i] - a[i]) - t * (d[i] - b[i]))
        row[i] = carry ? v + correction * (previous[i] - keys[0][i]) : v
    }
    return row
}

// Unity and Filament both use local Z, X, Y rotation order. Retain the
// two independent transforms (sun and parent) for the whole transition.
function quaternion(values, offset, u) {
    const k = Math.PI / 360
    const x = k * (values[offset] * (1-u) + values[offset+3] * u)
    const y = k * (values[offset+1] * (1-u) + values[offset+4] * u)
    const z = k * (values[offset+2] * (1-u) + values[offset+5] * u)
    const cx = Math.cos(x), sx = Math.sin(x), cy = Math.cos(y), sy = Math.sin(y)
    const cz = Math.cos(z), sz = Math.sin(z)
    return [cy*sx*cz + sy*cx*sz, sy*cx*cz - cy*sx*sz, cy*cx*sz - sy*sx*cz, cy*cx*cz + sy*sx*sz]
}

function slerp(a, b, t) {
    const dot = a[0]*b[0] + a[1]*b[1] + a[2]*b[2] + a[3]*b[3]
    const k = Math.acos(Math.min(1, Math.abs(dot)))
    const p = k < .0001 ? 1-t : Math.sin(k*(1-t)) / Math.sin(k)
    const r = (dot < 0 ? -1 : 1) * (k < .0001 ? t : Math.sin(k*t) / Math.sin(k))
    return [p*a[0]+r*b[0], p*a[1]+r*b[1], p*a[2]+r*b[2], p*a[3]+r*b[3]]
}

function rotate(q, x, y, z) {
    const a = 2 * (q[1]*z - q[2]*y), b = 2 * (q[2]*x - q[0]*z), c = 2 * (q[0]*y - q[1]*x)
    return [x + q[3]*a + q[1]*c - q[2]*b, y + q[3]*b + q[2]*a - q[0]*c, z + q[3]*c + q[0]*b - q[1]*a]
}

function daylight(track, key, fraction) {
    if (!track?.light || !key) return null
    const night = Math.max(0, 1.5 * Math.abs(2*fraction - 1) - .5)
    return key.split("2").map(state => {
        const params = track.light[state]
        return [quaternion(params, 0, state === "aod" ? fraction : night), quaternion(params, 6, night)]
    })
}

function localLight(track, root, pair, u) {
    const dir = rotate(slerp(pair[0][0], pair[1][0], u), 0, 0, -1)
    const v = rotate(slerp(pair[0][1], pair[1][1], u), dir[0], dir[1], dir[2])
    if (track.sphere) {
        const m = track.sphere
        return [m[0]*v[0]+m[1]*v[1]+m[2]*v[2], m[3]*v[0]+m[4]*v[1]+m[5]*v[2], m[6]*v[0]+m[7]*v[1]+m[8]*v[2]]
    }
    const earth = track.kind === "earth", k = Math.PI / 180
    const pitch = earth ? 0 : k*20*(1-root)
    const bank = -k*((earth ? 29 : 0)*(1-root) + track.tilt*root)
    const y = Math.cos(pitch)*v[1] - Math.sin(pitch)*v[2]
    return [Math.cos(bank)*v[0]-Math.sin(bank)*y, Math.sin(bank)*v[0]+Math.cos(bank)*y,
            Math.sin(pitch)*v[1]+Math.cos(pitch)*v[2]]
}

function angle(degrees) {
    return degrees - 360 * Math.floor((degrees + 180) / 360)
}

// CameraCtrl resets the sky speed at each switch, then approaches its
// resting speed by 100 degrees/s². Integrate in seconds, including the
// instant it reaches that limit. The angle survives an interrupted flight.
function skyAngle(track, clip, origin, seconds) {
    if (!track?.starSize) return 0
    const speed = track.sky[1], drift = track.sky[2]
    let start = speed
    if (track.spin && clip.endsWith("2home")) {
        const path = track[clip]
        const yaw = origin?.pose?.[23] ?? path[0][23]
        if (angle(path[path.length-1][23] - yaw) > 0) start = -speed
    } else if (!track.spin && clip.endsWith("2home")) {
        start = drift
    }
    const difference = start - drift
    const coast = Math.min(seconds, Math.abs(difference) / 100)
    return angle((origin?.stars ?? 0) + drift * seconds
        + (difference - Math.sign(difference) * 50 * coast) * coast)
}

// Rebase the relative sweep on the last displayed meridian. The desktop
// approach always takes the short arc to the selected landscape. Never
// mutate the sampled endpoint, which is shared by the next playback.
function orbit(track, clip, light, row, previous, t, carry, idle) {
    const path = track[clip], first = path[0], last = path[path.length - 1]
    const prev = previous?.length === 24 ? previous : first
    const view = row.slice()
    let fraction = row[21]
    if (track.spin) {
        const initial = angle(prev[23])
        const delta = angle(last[23] - initial)
        const landing = clip.endsWith("2home")
        const rotation = row[23] - carry*(prev[23] - first[23]) - first[23]
        const progress = row[22] - carry*(prev[22] - first[22])
        let yaw = landing ? initial + delta*progress : initial + rotation
        if (clip === "home2lock" && track.ground) {
            // Super+L skips the Android screen-off / wake sequence. Its
            // native pullback alone leaves the landing site under the eye
            // (only ~2 degrees of travel on the return). Match the meridian
            // reached via AOD using the pack's own two relative rotations.
            const off = track.home2aod, wake = track.aod2lock
            const target = off[off.length-1][23] + wake[wake.length-1][23] - wake[0][23]
            // Reverse the approach's longitude channel. It holds while the
            // local mesh is in view, then turns without moving the map seam.
            const weight = 1 - sample(track.lock2home, 1-t, null, 0)[22]
            yaw = initial + angle(target - initial) * weight
        }
        view[23] = yaw - idle*360
        if (clip === "lock2home") {
            const amplitude = Math.min(1, .1 + Math.abs(track.filament ? yaw : delta)/180)
            const arc = track.arc * Math.sin(Math.PI*(1-(1-t)*(1-t))) * amplitude
            const tilt = (track.kind === "earth" ? 29 : 0)*(1-row[21]) + track.tilt*row[21]
            view[0] += arc * Math.cos(tilt*Math.PI/180)
            view[1] -= arc * Math.sin(tilt*Math.PI/180)
        }
        fraction = clip.startsWith("aod") ? 1-row[20] : clip.endsWith("aod") ? row[20]
            : landing ? Math.min(1, t*1.35) : Math.sin(t*Math.PI/2)
    }
    const sun = localLight(track, row[21], light, fraction)
    for (let i = 0; i < 3; ++i) view[12+i] = sun[i]*(1-carry) + prev[12+i]*carry
    return view
}
