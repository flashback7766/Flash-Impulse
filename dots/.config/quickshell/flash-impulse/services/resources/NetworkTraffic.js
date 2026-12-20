// Choose one default route. Adding every interface counts VPN and bridge
// traffic twice. A default IPv4 route wins, then IPv6 on v6-only hosts.
function defaultDevice(routes, ipv6) {
    let best = "";
    let metric = Infinity;
    for (const line of routes.split("\n")) {
        const f = line.trim().split(/\s+/);
        if (ipv6 ? (f.length < 10 || !/^0{32}$/.test(f[0]) || f[1] !== "00" || f[3] !== "00")
                 : (f.length < 8 || f[1] !== "00000000" || f[7] !== "00000000"))
            continue;
        const device = ipv6 ? f[9] : f[0];
        const flags = parseInt(ipv6 ? f[8] : f[3], 16);
        const cost = parseInt(ipv6 ? f[5] : f[6], ipv6 ? 16 : 10);
        if (device !== "lo" && device !== "*" && (flags & 0x201) === 1 && cost >= 0 && cost < metric) {
            metric = cost;
            best = device;
        }
    }
    return best;
}

function parseCounters(text, device) {
    if (!text || !device) return null;
    for (const line of text.split("\n")) {
        const split = line.lastIndexOf(":");
        if (split < 0 || line.slice(0, split).trim() !== device) continue;
        const fields = line.slice(split + 1).trim().split(/\s+/);
        if (fields.length < 16 || !/^\d+$/.test(fields[0]) || !/^\d+$/.test(fields[8]))
            return null;
        return { rx: Number(fields[0]), tx: Number(fields[8]) };
    }
    return null;
}

function sample(previous, device, counters, time, maxGap) {
    if (!counters) return null;
    const current = { device, time, rx: counters.rx, tx: counters.tx };
    const elapsed = previous ? time - previous.time : 0;
    // Warm up again on resume, interface changes and counter resets.
    if (elapsed > 0 && elapsed <= maxGap && previous.device === device &&
            current.rx >= previous.rx && current.tx >= previous.tx) {
        current.down = (current.rx - previous.rx) * 1000 / elapsed;
        current.up = (current.tx - previous.tx) * 1000 / elapsed;
    }
    return current;
}

function linkLabel(device, wireless) {
    if (/^(wl|ath|wifi)/.test(device) || wireless.split("\n").some(line => line.trim().startsWith(device + ":")))
        return "WIFI";
    if (/^(eth|en)/.test(device)) return "ETH";
    if (/^(tun|tap|wg|tailscale|vpn)/.test(device)) return "VPN";
    return "NET";
}
