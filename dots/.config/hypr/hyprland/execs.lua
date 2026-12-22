-- A live update must claim Power as well. Initial config evaluation runs
-- before the compositor has published its PID, so defer only that first run.
local function claimPowerKey()
    hl.exec_cmd("$HOME/.config/hypr/hyprland/scripts/power-key.sh")
end
local instance = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
if instance and is_file_exists(os.getenv("XDG_RUNTIME_DIR") .. "/hypr/" .. instance .. "/hyprland.lock") then
    claimPowerKey()
else
    hl.on("hyprland.start", claimPowerKey)
end

hl.on("hyprland.start", function ()
    -- Bar, wallpaper
    hl.exec_cmd("$HOME/.config/hypr/hyprland/scripts/start_geoclue_agent.sh")
    hl.exec_cmd("$HOME/.config/hypr/hyprland/scripts/flash-shell.py")
    hl.exec_cmd("$HOME/.config/hypr/custom/scripts/__restore_video_wallpaper.sh")

    -- Core components (authentication, lock screen, notification daemon)
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("dbus-update-activation-environment --all")
    hl.exec_cmd("sleep 1 && dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP") -- Some fix idk

    -- Audio
    hl.exec_cmd("easyeffects --hide-window --service-mode")

    -- Clipboard: history
    --hl.exec_cmd("wl-paste --watch cliphist store")
    hl.exec_cmd("wl-paste --type text --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'")
    hl.exec_cmd("wl-paste --type image --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'")

    -- Cursor
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Classic 24")
end)
