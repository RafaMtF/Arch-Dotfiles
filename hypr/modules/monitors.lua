------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/configuring/core/monitors/
hl.monitor({
    output   = "DP-1",
    mode     = "3440x1440@200",
    position = "1080x500",
    scale    = "auto",
    bitdepth = 10
})

hl.monitor({
    output = "HDMI-A-1",
    mode = "1920x1080@165",
    position = "0x0",
    scale = "auto",
    transform = 1
})
