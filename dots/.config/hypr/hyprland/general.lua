-- Load defaults + user overrides so `performanceMode` is known before it is used
-- below. keybinds.lua does the same; requiring twice is a no-op in Lua.
require("hyprland.variables")
if is_file_exists(HOME .. "/.config/hypr/custom/variables.lua") then
    require("custom.variables")
end

-- Low-end profile: same shapes, spacing and colours, but effects that scale with
-- pixel count are dialled back. Blur cost is roughly passes x radius x area, so
-- 1 pass at radius 4 is around an order of magnitude cheaper than 3 at 10 while
-- still reading as frosted glass. Set `performanceMode = true` in
-- ~/.config/hypr/custom/variables.lua on old hardware.
local perf = (performanceMode == true)

-- Hyprland animation speed is a duration in deciseconds. Shortening every
-- animation cuts the number of composited frames per interaction, which is
-- where a weak GPU actually stutters. Floor at 0.5 so nothing becomes an
-- instant cut.
local function aspeed(s)
    if not perf then return s end
    return math.max(0.5, s * 0.6)
end

-- MONITOR CONFIG
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})
hl.gesture({
    fingers = 3,
    direction = "pinch",
    action = "fullscreen"
})
hl.gesture({
    fingers = 4,
    direction = "up",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:overviewWorkspacesToggle"))
    end
})
hl.gesture({
    fingers = 4,
    direction = "down",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:overviewWorkspacesToggle"))
    end
})

hl.config({
    gestures = {
        workspace_swipe_distance = 300,
        workspace_swipe_invert = true,
        workspace_swipe_min_speed_to_force = 30,
        workspace_swipe_cancel_ratio = 0.5,
        workspace_swipe_create_new = true,
        workspace_swipe_direction_lock = true,
        workspace_swipe_direction_lock_threshold = 10
    },
    general = {
        -- Match Impulse.qml. Two inner half-gaps form one groupGap,
        -- and the outer inset lines up with the floating bar.
        gaps_in = 6,
        gaps_out = 16,
        gaps_workspaces = 50,

        border_size = 1,

        col = {
            active_border = "rgba(0DB7D455)",
            inactive_border = "rgba(31313600)"
        },
        resize_on_border = true,

        no_focus_fallback = false,
        allow_tearing = true, -- This just allows the `immediate` window rule to work
        snap = {
            enabled = true,
            window_gap = 12,
            monitor_gap = 16,
            respect_gaps = true
        }
    },
    decoration = {
        -- Qt Quick Rectangle uses circular corners at Impulse.panelRadius.
        rounding_power = 2.0,
        rounding = 12,

        active_opacity = 1.0,
        inactive_opacity = 0.94,

        blur = {
            enabled = true,
            xray = true,
            special = false,
            new_optimizations = true,
            size = perf and 4 or 10,
            passes = perf and 1 or 3,
            brightness = 1,
            noise = 0.05,
            contrast = 0.89,
            vibrancy = 0.5,
            vibrancy_darkness = 0.5,
            popups = false,
            popups_ignorealpha = 0.6,
            input_methods = true,
            input_methods_ignorealpha = 0.8
        },
        shadow = {
            -- render_power is the expensive knob here; 4 is the softest falloff
            -- Hyprland 0.57 takes (the ceiling moved down from 10).
            enabled = not perf,
            range = perf and 8 or 20,
            offset = {0, 2},
            render_power = perf and 2 or 4,
            color = "rgba(00000020)"

        },
        -- Dim
        dim_inactive = true,
        dim_strength = 0.08,
        dim_special = 0.2
    },
    animations = {
        enabled = true
    },
    dwindle = {
        preserve_split = true,
        smart_split = false,
        smart_resizing = false
        -- precise_mouse_move = true,
    },
})
-- Curves
hl.curve("expressiveFastSpatial", {
    type = "bezier",
    points = {{0.42, 1.67}, {0.21, 0.90}}
})
hl.curve("expressiveSlowSpatial", {
    type = "bezier",
    points = {{0.39, 1.29}, {0.35, 0.98}}
})
hl.curve("expressiveDefaultSpatial", {
    type = "bezier",
    points = {{0.38, 1.21}, {0.22, 1.00}}
})
hl.curve("emphasizedDecel", {
    type = "bezier",
    points = {{0.05, 0.7}, {0.1, 1}}
})
hl.curve("emphasizedAccel", {
    type = "bezier",
    points = {{0.3, 0}, {0.8, 0.15}}
})
hl.curve("standardDecel", {
    type = "bezier",
    points = {{0, 0}, {0, 1}}
})
hl.curve("menu_decel", {
    type = "bezier",
    points = {{0.1, 1}, {0, 1}}
})
hl.curve("menu_accel", {
    type = "bezier",
    points = {{0.52, 0.03}, {0.72, 0.08}}
})
hl.curve("stall", {
    type = "bezier",
    points = {{1, -0.1}, {0.7, 0.85}}
})
-- Configs
-- windows
hl.animation({
    leaf = "windowsIn",
    enabled = true,
    speed = aspeed(3),
    bezier = "emphasizedDecel",
    style = "popin 80%"
})
hl.animation({
    leaf = "fadeIn",
    enabled = true,
    speed = aspeed(3),
    bezier = "emphasizedDecel"
})
hl.animation({
    leaf = "windowsOut",
    enabled = true,
    speed = aspeed(2),
    bezier = "emphasizedDecel",
    style = "popin 90%"
})
hl.animation({
    leaf = "fadeOut",
    enabled = true,
    speed = aspeed(2),
    bezier = "emphasizedDecel"
})
hl.animation({
    leaf = "windowsMove",
    enabled = true,
    speed = aspeed(3),
    bezier = "emphasizedDecel",
    style = "slide"
})
hl.animation({
    leaf = "border",
    enabled = true,
    speed = aspeed(10),
    bezier = "emphasizedDecel"
})

-- layers
hl.animation({
    leaf = "layersIn",
    enabled = true,
    speed = aspeed(2.7),
    bezier = "emphasizedDecel",
    style = "popin 93%"
})
hl.animation({
    leaf = "layersOut",
    enabled = true,
    speed = aspeed(2.4),
    bezier = "menu_accel",
    style = "popin 94%"
})
-- fade
hl.animation({
    leaf = "fadeLayersIn",
    enabled = true,
    speed = aspeed(0.5),
    bezier = "menu_decel"
})
hl.animation({
    leaf = "fadeLayersOut",
    enabled = true,
    speed = aspeed(2.7),
    bezier = "stall"
})
-- workspaces
hl.animation({
    leaf = "workspaces",
    enabled = true,
    speed = aspeed(7),
    bezier = "menu_decel",
    style = "slide"
})
-- specialWorkspace
hl.animation({
    leaf = "specialWorkspaceIn",
    enabled = true,
    speed = aspeed(2.6),
    bezier = "expressiveFastSpatial",
    style = "slidevert top 50%"
})
hl.animation({
    leaf = "specialWorkspaceOut",
    enabled = true,
    speed = aspeed(2.0),
    bezier = "emphasizedAccel",
    style = "slidevert bottom 50%"
})
-- zoom
hl.animation({
    leaf = "zoomFactor",
    enabled = true,
    speed = aspeed(3),
    bezier = "standardDecel"
})

hl.config({
    input = {
        kb_layout = "us,ru",
        kb_options = "grp:alt_shift_toggle",
        numlock_by_default = true,
        repeat_delay = 250,
        repeat_rate = 35,

        follow_mouse = 1,
        mouse_refocus = true,
        follow_mouse_threshold = 0,
        off_window_axis_events = 2,

        touchpad = {
            natural_scroll = true,
            disable_while_typing = true,
            clickfinger_behavior = true,
            scroll_factor = 0.7
        }
    },

    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        vrr = 2,
        mouse_move_enables_dpms = true,
        mouse_move_focuses_monitor = true,
        key_press_enables_dpms = true,
        animate_manual_resizes = false,
        animate_mouse_windowdragging = false,
        enable_swallow = false,
        swallow_regex = "(foot|kitty|allacritty|Alacritty)",
        on_focus_under_fullscreen = 2,
        allow_session_lock_restore = true,
        -- The lock draws its own opaque scene. Do not keep compositing
        -- applications underneath it while the display is in AOD.
        session_lock_xray = false,
        initial_workspace_tracking = false,
        focus_on_activate = false
    },

    binds = {
        scroll_event_delay = 0,
        hide_special_on_workspace_change = true
    },

    cursor = {
        zoom_factor = 1,
        zoom_rigid = false,
        zoom_disable_aa = true,
        hotspot_padding = 1
    },

    xwayland = {
        force_zero_scaling = true
    }
})
