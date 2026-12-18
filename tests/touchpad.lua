-- Run from the repository root. The marker is scoped to a Hyprland instance.
local installed = true
local session = "old"
local markers = {}
local function check(expected)
    local tap = true
    local env = {
        hl = { config = function(c) tap = c.input.touchpad.tap_to_click end },
        os = { getenv = function(key)
            if key == "XDG_RUNTIME_DIR" then return "/runtime" end
            return session
        end },
        io = { open = function(path, mode)
            if path == "/usr/lib/pkgconfig/libinput.pc" then
                return {read = function() return installed and "Version: 1.33.0\n" or "Version: 1.33.1\n" end,
                        close = function() end}
            end
            assert(mode == "w")
            markers[path] = true
            return { close = function() end }
        end },
        is_file_exists = function(path)
            if path:match("^/var/lib/pacman/") then return installed end
            return markers[path]
        end
    }
    assert(loadfile("dots/.config/hypr/hyprland/libinput.lua", "t", env))()
    assert(tap == expected)
end
check(false)
installed = false
check(false)
session = "new"
check(true)
print("Touchpad guard passed")
