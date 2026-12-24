--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Ignore maximize requests from all apps. You'll probably like this.
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },

    suppress_event = "maximize",
})

-- Fix some dragging issues with XWayland
hl.window_rule({
    name     = "fix-xwayland-drags",
    match    = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

hl.window_rule({
    name = "Discord",
    match = { class = "discord" },
    workspace = 5
})

hl.window_rule({
    name = "Steam",
    match = { class = "steam" },
    workspace = 8
})

hl.window_rule({
    name = "Steam friends",
    match = {
        title = "Friends List",
    },
    float = true,
    center = true,
    workspace = 8
})

hl.window_rule({
    name = "Steam settings",
    match = {
        title = "Steam Settings",
    },
    float = true,
    center = true,
    workspace = 8
})

hl.window_rule({
    name = "Gamescope",
    match = {
        class = "gamescope",
    },
    fullscreen = true,
    immediate = true,
    workspace = 9
})

hl.workspace_rule({ workspace = "1", monitor = "HDMI-A-1" })
hl.workspace_rule({ workspace = "2", monitor = "DP-1" })
hl.workspace_rule({ workspace = "3", monitor = "DP-1" })
hl.workspace_rule({ workspace = "4", monitor = "DP-1" })
hl.workspace_rule({ workspace = "5", monitor = "DP-1" })
hl.workspace_rule({ workspace = "6", monitor = "DP-1" })
hl.workspace_rule({ workspace = "7", monitor = "DP-1" })
hl.workspace_rule({ workspace = "8", monitor = "DP-1" })
hl.workspace_rule({ workspace = "9", monitor = "DP-1" })
hl.workspace_rule({ workspace = "10", monitor = "DP-1" })
