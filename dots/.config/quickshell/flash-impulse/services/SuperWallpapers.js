.pragma library

const counts = { earth: 5, mars: 5, moon: 5, saturn: 3, geometry: 2, snowmountain: 7 }

function library(text) {
    try {
        const index = JSON.parse(text)
        if (index.version !== 1 || !Array.isArray(index.packs)) return []
        const seen = new Set()
        return index.packs.filter(p => {
            if (!p || typeof p.key !== "string"
                || !/^(earth|mars|moon|saturn|geometry|snowmountain)-[0-9a-f]{12}$/.test(p.key)
                || p.family !== p.key.split("-")[0] || counts[p.family] !== p.count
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

function tracks(text, stride) {
    try {
        const source = JSON.parse(text)
        for (const key of ["home2lock", "home2aod", "lock2home", "lock2aod", "aod2lock", "aod2home"]) {
            const clip = source[key]
            if (!Array.isArray(clip) || clip.length !== 61 || !clip.every(row =>
                Array.isArray(row) && row.length === stride && row.every(x => Number.isFinite(x)
                    && (stride === 2 ? x >= 0 && x <= 1 : Math.abs(x) < 500))))
                return null
        }
        return source
    } catch (_) { return null }
}
