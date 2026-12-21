// Keep the graph and the live SPA parameters in sync. Only numeric values
// enter the graph from config, never a path, plugin name or command.
const frequencies = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]

function mixerNodes(nodes) {
    const groups = {outputAppNodes: [], inputAppNodes: [], outputDevices: [], inputDevices: []}
    for (const node of nodes ?? []) {
        if (!node?.audio || typeof node.isSink !== "boolean") continue
        if (node.name === "effect_input.flash_impulse" || node.name === "effect_output.flash_impulse") continue
        const list = node.isStream
            ? (node.isSink ? groups.outputAppNodes : groups.inputAppNodes)
            : (node.isSink ? groups.outputDevices : groups.inputDevices)
        list.push(node)
    }
    return groups
}

function limit(x, low, high, fallback = 0) {
    return Number.isFinite(x) ? Math.max(low, Math.min(high, x)) : fallback
}

function controls(options) {
    const bands = frequencies.map((_, i) => limit(options?.bands?.[i], -12, 12))
    const width = limit(options?.stereo, 0, 160, 100) / 100
    const room = limit(options?.room, 0, 100) * 0.0018 * Math.min(1, width)
    // Allow for the skirts of adjacent octave bands. Summing all ten
    // boosts would all but mute the output for a broad lift.
    const positive = i => Math.max(0, bands[i] || 0)
    const peak = Math.max(...bands.map((_, i) => positive(i)
        + 0.25 * (positive(i - 1) + positive(i + 1))
        + 0.05 * (positive(i - 2) + positive(i + 2))))
    const gain = Math.pow(10, -peak / 20) / (Math.max(1, width) + room)
    return {bands, mix: {"Gain 1": gain * (1 + width) / 2,
        "Gain 2": gain * (1 - width) / 2, "Gain 3": gain * room}}
}

function graph(options) {
    const values = controls(options)
    const nodes = [], links = []
    for (const side of ["l", "r"]) {
        const own = side === "l" ? "L" : "R"
        const other = side === "l" ? "R" : "L"
        frequencies.forEach((freq, i) => {
            const label = i === 0 ? "bq_lowshelf" : i === frequencies.length - 1 ? "bq_highshelf" : "bq_peaking"
            nodes.push({type: "builtin", name: side + i, label,
                control: {Freq: freq, Q: label === "bq_peaking" ? 1.41 : 0.707, Gain: values.bands[i]}})
            if (i > 0) links.push({output: side + (i - 1) + ":Out", input: side + i + ":In"})
        })
        nodes.push({type: "builtin", name: "delay" + own, label: "delay",
            config: {"max-delay": 0.05}, control: {"Delay (s)": side === "l" ? 0.013 : 0.019}})
        nodes.push({type: "builtin", name: "mix" + own, label: "mixer", control: values.mix})
        const output = side + (frequencies.length - 1) + ":Out"
        links.push({output, input: "mix" + own + ":In 1"},
            {output, input: "mix" + other + ":In 2"},
            {output, input: "delay" + own + ":In"},
            {output: "delay" + own + ":Out", input: "mix" + other + ":In 3"})
    }
    return JSON.stringify({
        "node.description": "Flash-Impulse EQ", "media.name": "Flash-Impulse EQ",
        "audio.channels": 2, "audio.position": ["FL", "FR"],
        "filter.graph": {nodes, links, inputs: ["l0:In", "r0:In"], outputs: ["mixL:Out", "mixR:Out"]},
        "capture.props": {
            "node.name": "effect_input.flash_impulse", "media.class": "Audio/Sink",
            "node.virtual": true, "priority.session": 0,
            "filter.smart": true, "filter.smart.name": "flash-impulse"
        },
        "playback.props": {"node.name": "effect_output.flash_impulse", "node.passive": true}
    })
}

function params(options) {
    const values = controls(options)
    const fields = []
    for (const side of ["l", "r"]) {
        values.bands.forEach((db, i) => fields.push('"' + side + i + ':Gain" ' + db.toFixed(5)))
        for (const key of Object.keys(values.mix)) {
            fields.push('"mix' + side.toUpperCase() + ':' + key + '" ' + values.mix[key].toFixed(6))
        }
    }
    return "{ params = [ " + fields.join(" ") + " ] }"
}
