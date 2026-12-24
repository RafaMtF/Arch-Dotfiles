-------------------
---- AUTOSTART ----
-------------------

hl.on("hyprland.start", function()
    -- hl.exec_cmd("discord --silent & steam --silent")
    hl.exec_cmd("waybar & hyprpaper & dunst")
    hl.exec_cmd("systemctl --user start polkit-kde-agent")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)
