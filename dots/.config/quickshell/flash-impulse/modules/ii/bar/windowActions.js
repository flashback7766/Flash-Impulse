// Never substitute the focused client if the original window disappeared.
function matches(client, target) {
    return !!target && !!client && /^0x[0-9a-f]+$/i.test(target.address)
        && target.address === client.address && client.mapped && !client.hidden
        && Number.isInteger(target.pid) && target.pid > 0 && target.pid === client.pid
}

function command(client, target, verb, workspace) {
    if (!matches(client, target)) return ""
    const selector = 'window = "address:' + target.address + '"'
    switch (verb) {
    case "maximize":
    case "fullscreen":
        const mode = verb === "maximize" ? "maximized" : "fullscreen"
        return 'hl.dsp.window.fullscreen({' + selector + ', mode = "' + mode + '", action = "toggle"})'
    case "float":
        return client.pinned ? "" : 'hl.dsp.window.float({' + selector + ', action = "toggle"})'
    case "pin":
        return client.floating ? "hl.dsp.window.pin({" + selector + "})" : ""
    case "move":
        if (client.pinned || !Number.isInteger(workspace) || workspace < 1 || workspace > 100
            || workspace === client.workspace?.id) return ""
        return "hl.dsp.window.move({" + selector + ", workspace = " + workspace + ", follow = false})"
    case "close":
        return "hl.dsp.window.close({" + selector + "})"
    default:
        return ""
    }
}
