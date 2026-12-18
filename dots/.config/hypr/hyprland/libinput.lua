-- libinput #1389: 1.33.0 can abort on a palm release. Fixed in 1.33.1.
-- Keep the workaround for this instance across upgrades and config reloads.
local instance = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
local runtime = os.getenv("XDG_RUNTIME_DIR")
local marker = runtime and instance and (runtime .. "/hypr/" .. instance .. "/libinput-1.33.0")
local pc = io.open("/usr/lib/pkgconfig/libinput.pc", "r")
local affected = pc and pc:read("*a"):match("Version:%s*1%.33%.0%s")
if pc then pc:close() end
local marked = marker and is_file_exists(marker)
if affected and marker and not marked then
    local file = io.open(marker, "w")
    if file then file:close() end
end
if affected or marked then
    hl.config({ input = { touchpad = { tap_to_click = false } } })
end
