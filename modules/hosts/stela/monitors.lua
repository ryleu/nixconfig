-- stela's monitors (especially at work)

-- integrated monitor
local internal = { output = "eDP-1", mode = "2880x1800", position = "0x1080", scale = 1.5, disabled = false }
hl.monitor(internal)
-- in theory the panel supports HDR & VRR and has good dcip3 coverage
--     bitdepth = 10, cm = "dcip3", vrr = 1
hl.workspace_rule({ workspace = "1", monitor = "eDP-1", default = true, persistent = true })

-- horizontal monitor on top
local horizontals = { "desc:Dell Inc. DELL P2722H FRL6293", "desc:Dell Inc. DELL P2722H H2L6293" }
for _, display in ipairs(horizontals) do
    hl.monitor({
        output = display,
        mode = "1920x1080",
        position = "0x0",
        scale = 1,
    })
    hl.workspace_rule({ workspace = "6", monitor = display, default = true, persistent = true })
end

-- vertical monitor on the right
local verticals = { "desc:Dell Inc. DELL P2722H 6QL6293", "desc:Dell Inc. DELL P2722H 53L6293" }
for _, display in ipairs(verticals) do
    hl.monitor({
        output = display,
        mode = "1920x1080",
        position = "1920x0",
        scale = 1,
        transform = 3,
    })
    hl.workspace_rule({ workspace = "11", monitor = display, default = true, persistent = true })
end

-- portable monitor, to the right of the internal display
local portable = "desc:AOC 16T15 A6T1537Z04474"
hl.monitor({
    output = portable,
    mode = "1920x1080",
    position = "1920x1080",
    scale = 1,
})
hl.workspace_rule({ workspace = "11", monitor = portable, default = true, persistent = true })

-- 1440p 144hz monitor at home, to the right
hl.monitor({
    output = "desc:Dell Inc. S2719DGF FNWP7P2",
    mode = "2560x1440@144",
    position = "1920x0",
    scale = 1,
})

-- docked mode
local function lid_closed()
    local f = io.open("/proc/acpi/button/lid/LID/state")
    if not f then
        return false
    end
    local state = f:read("a")
    f:close()
    return state:find("closed") ~= nil
end

-- has a non-removed monitor other than the internal
local function has_external(removed)
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= internal.output and not (removed and m.name == removed.name) then
            return true
        end
    end
    return false
end

local function sync_internal(closed, removed)
    if closed and has_external(removed) then
        hl.monitor({ output = internal.output, disabled = true })
    else
        hl.monitor(internal)
    end
end

hl.bind("switch:on:Lid Switch", function()
    sync_internal(true)
end, { locked = true })
hl.bind("switch:off:Lid Switch", function()
    sync_internal(false)
end, { locked = true })

hl.on("monitor.added", function(monitor)
    if monitor.name ~= internal.output then
        sync_internal(lid_closed())
    end
end)
hl.on("monitor.removed", function(monitor)
    if monitor.name ~= internal.output then
        sync_internal(lid_closed(), monitor)
    end
end)

-- x apps do not scale themselves on the hidpi panel
hl.env("GDK_SCALE", "2")
hl.env("QT_SCREEN_SCALE_FACTORS", "XWAYLAND0=2;XWAYLAND1=2;XWAYLAND2=2;XWAYLAND3=2")
hl.env("_JAVA_OPTIONS", "-Dsun.java2d.uiScale=2")
