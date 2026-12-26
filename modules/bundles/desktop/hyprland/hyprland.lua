-- @placeholder@ strings get subbed by default.nix

-- compositor settings

hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 6,
        border_size = 1,
    },

    decoration = {
        rounding = 0,
    },

    misc = {
        force_default_wallpaper = 1, -- no anime girl
        disable_hyprland_logo = true,
        disable_splash_rendering = true, -- no random text on default wallpaper
        enable_anr_dialog = false, -- no application-not-responding dialog
        middle_click_paste = false,
    },

    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },

    -- no more blurry xwayland
    xwayland = {
        force_zero_scaling = true,
    },

    -- see https://wiki.hypr.land/Configuring/Layouts/Dwindle-Layout/ for more
    dwindle = {
        preserve_split = false,
        force_split = 2,
        split_width_multiplier = 1.5, -- 16:9
    },

    -- see https://wiki.hypr.land/Configuring/Layouts/Master-Layout/ for more
    master = {
        new_status = "master",
    },

    -- https://wiki.hypr.land/Configuring/Basics/Variables/#input
    input = {
        kb_layout = "us",
        kb_variant = "",
        kb_model = "",
        kb_options = "",
        kb_rules = "",

        follow_mouse = 1,
        accel_profile = "adaptive",
        sensitivity = 0.2,

        touchpad = {
            natural_scroll = true,
            clickfinger_behavior = true,
            tap_to_click = true,
            disable_while_typing = false,
        },
    },

    animations = {
        enabled = true,
    },
})

-- bezier curves
-- slow animations are for unixporn, not for real people

hl.curve("specialWorkSwitch", { type = "bezier", points = { { 0.05, 0.5 }, { 0.1, 1 } } })
hl.curve("emphasizedAccel", { type = "bezier", points = { { 0.3, 0 }, { 0.5, 0.15 } } })
hl.curve("emphasizedDecel", { type = "bezier", points = { { 0.05, 0.5 }, { 0.1, 1 } } })
hl.curve("standard", { type = "bezier", points = { { 0.2, 0 }, { 0, 1 } } })

-- animations

hl.animation({ leaf = "layersIn", enabled = true, speed = 1, bezier = "emphasizedDecel", style = "slide" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1, bezier = "emphasizedAccel", style = "slide" })
hl.animation({ leaf = "fadeLayers", enabled = true, speed = 1, bezier = "standard" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 1, bezier = "emphasizedDecel" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1, bezier = "emphasizedAccel" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 1, bezier = "standard" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1, bezier = "standard" })
-- both ways a special workspace moves, in one go. the style gets swapped
-- for a moment when flipping between magic workspaces
local function special_animation(style_in, style_out)
    hl.animation({
        leaf = "specialWorkspaceIn",
        enabled = true,
        speed = 1,
        bezier = "emphasizedAccel",
        style = style_in,
    })
    hl.animation({
        leaf = "specialWorkspaceOut",
        enabled = true,
        speed = 1,
        bezier = "emphasizedAccel",
        style = style_out,
    })
end
-- drops in from the top, and leaves the same way
special_animation("slidevert top", "slidevert bottom")
hl.animation({ leaf = "fade", enabled = true, speed = 1, bezier = "standard" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = 1, bezier = "standard" })
hl.animation({ leaf = "border", enabled = true, speed = 1, bezier = "standard" })

-- monitor / env / windowrule

-- any monitor without a rule of its own. machines declare their own
-- monitors in parts/hosts/<name>/monitors.lua
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

-- makes some electron apps work a bit better
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")

-- see https://wiki.hypr.land/Configuring/Basics/Window-Rules/ for more
hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })
-- fullscreen/maximized windows get a cyan border
hl.window_rule({ match = { fullscreen = true }, border_color = "@cyan@" })
-- float and center the file picker
hl.window_rule({ match = { class = "yazi-picker" }, float = true })
hl.window_rule({ match = { class = "yazi-picker" }, size = "960 540" })
hl.window_rule({ match = { class = "yazi-picker" }, center = true })

-- don't animate slurp's selection overlay closing, or screenshots
-- capture the gray overlay mid-slide
hl.layer_rule({ match = { namespace = "^selection$" }, no_anim = true })

-- swaync slides in from the right instead
hl.layer_rule({ match = { namespace = "^swaync-notification-window$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^swaync-control-center$" }, animation = "slide right" })

-- fix some dragging issues with xwayland
hl.window_rule({
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
        float = true,
        fullscreen = false,
        pin = false,
    },
    no_focus = true,
})

-- devices

-- evil mouse at work that moves at 1 pixel per mile
hl.device({ name = "logitech-optical-usb-mouse", sensitivity = 1.0 })

-- keybinds
-- See https://wiki.hypr.land/Configuring/Basics/Binds/ for more

hl.bind("SUPER + RETURN", hl.dsp.exec_cmd("@kitty@"))
hl.bind("SUPER + C", hl.dsp.window.close())
hl.bind("SUPER + SHIFT + ESCAPE", hl.dsp.exit())
hl.bind("SUPER + E", hl.dsp.exec_cmd("@file_manager@"))
hl.bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind("SUPER + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind("SUPER + ESCAPE", hl.dsp.exec_cmd("@hyprlock@ --grace 0"))
-- emoji picker
hl.bind("SUPER + PERIOD", hl.dsp.exec_cmd("@rofimoji@"))

-- move focus with mainMod + H J K L
hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }))

-- scroll through existing workspaces with mainMod + scroll
-- also gestures for swiping left or right
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/

hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "-1" }))
hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "+1" }))

hl.config({
    gestures = {
        workspace_swipe_use_r = true,
        -- commit on short swipes / quick flicks instead of snapping back
        workspace_swipe_cancel_ratio = 0.15,
        workspace_swipe_min_speed_to_force = 5,
    },
})

-- magic workspaces --

local magic = { "A", "S", "D" }
-- default magic workspace is D
local last_magic = "D"

local function special_name(ws)
    return (ws.name:gsub("^special:", ""))
end

-- find the currently open magic workspace's index in `magic`
local function magic_index()
    local ws = hl.get_active_special_workspace()
    if not ws then
        return nil
    end
    local name = special_name(ws)
    for i, n in ipairs(magic) do
        if n == name then
            return i
        end
    end
end

-- toggle magic workspace `to`. going from one magic workspace to another
-- slides sideways, the way normal workspaces do, instead of vertically
local function toggle_magic(to)
    local from = magic_index()
    if not from or from == to then
        hl.dispatch(hl.dsp.workspace.toggle_special(magic[to]))
        return
    end
    -- the style is only read as the animation starts, so it can go
    -- straight back
    local side = to > from and "slide right" or "slide left"
    special_animation(side, side)
    hl.dispatch(hl.dsp.workspace.toggle_special(magic[to]))
    special_animation("slidevert top", "slidevert bottom")
end

for i, name in ipairs(magic) do
    hl.bind("SUPER + " .. name, function()
        toggle_magic(i)
    end)
    hl.bind("SUPER + SHIFT + " .. name, hl.dsp.window.move({ workspace = "special:" .. name }))
end

-- close whichever special workspace is open, if any
local function close_special()
    local ws = hl.get_active_special_workspace()
    if ws then
        hl.dispatch(hl.dsp.workspace.toggle_special(special_name(ws)))
    end
end
hl.bind("SUPER + G", close_special)

-- flip to the magic workspace `step` places over. stops at the ends
local function flip_magic(step)
    return function()
        local i = magic_index()
        if i and magic[i + step] then
            toggle_magic(i + step)
        end
    end
end

-- only one gesture can own 3 fingers sideways, so it gets swapped: the
-- normal workspace swipe, or flipping through the magic workspaces while
-- one of them is open
local swipe_workspaces = { { fingers = 3, direction = "horizontal", action = "workspace" } }
local swipe_magic = {
    { fingers = 3, direction = "left", action = flip_magic(1) },
    { fingers = 3, direction = "right", action = flip_magic(-1) },
}
local swipes = swipe_workspaces

local function set_swipes(want)
    if want == swipes then
        return
    end
    for _, g in ipairs(swipes) do
        hl.gesture({ fingers = g.fingers, direction = g.direction, action = "unset" })
    end
    for _, g in ipairs(want) do
        hl.gesture(g)
    end
    swipes = want
end

local function sync_magic()
    local ws = hl.get_active_special_workspace()
    if ws then
        local name = special_name(ws)
        for _, n in ipairs(magic) do
            if n == name then
                last_magic = name
            end
        end
    end
    set_swipes(ws and swipe_magic or swipe_workspaces)
end

for _, g in ipairs(swipes) do
    hl.gesture(g)
end
-- a magic workspace can still be open across a config reload
sync_magic()
hl.on("workspace.special_active", sync_magic)
-- the other monitor may or may not have one open
hl.on("monitor.focused", sync_magic)

-- cool gestures to full screen / magic workspace
hl.gesture({
    fingers = 3,
    direction = "up",
    action = function()
        if hl.get_active_special_workspace() then
            close_special()
        else
            local win = hl.get_active_window()
            if not (win and win.fullscreen > 0) then
                hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized" }))
            end
        end
    end,
})

hl.gesture({
    fingers = 3,
    direction = "down",
    action = function()
        local win = hl.get_active_window()
        if win and win.fullscreen > 0 then
            hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized" }))
        elseif not hl.get_active_special_workspace() then
            hl.dispatch(hl.dsp.workspace.toggle_special(last_magic))
        end
    end,
})

-- app runner
hl.bind("SUPER + R", hl.dsp.exec_cmd("@fuzzel@"))
hl.bind("SUPER + SHIFT + code:201", hl.dsp.exec_cmd("@fuzzel@"))

-- monitor control
hl.bind("SUPER + M", hl.dsp.exec_cmd("@kitty@ -o confirm_os_window_close=0 --name Hyprmon @hyprmon@", { float = true }))

-- screenshot
hl.bind("PRINT", hl.dsp.exec_cmd("@hyprshot@ -z -m output -m active --clipboard-only"))
hl.bind("SHIFT + PRINT", hl.dsp.exec_cmd("@hyprshot@ -m region --clipboard-only"))
hl.bind("CTRL + PRINT", hl.dsp.exec_cmd("@hyprshot@ -z -m window --clipboard-only"))

-- workspaces 1-10 on SUPER+[1-0], 11-20 on SUPER+ALT+[1-0]
-- going to one also puts away the magic workspace, if one is open
local function go_to(n)
    return function()
        close_special()
        hl.dispatch(hl.dsp.focus({ workspace = n }))
    end
end
for n = 1, 10 do
    local key = n % 10
    hl.bind("SUPER + " .. key, go_to(n))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = n, follow = false }))
    hl.bind("SUPER + ALT + " .. key, go_to(n + 10))
    hl.bind("SUPER + ALT + SHIFT + " .. key, hl.dsp.window.move({ workspace = n + 10, follow = false }))
end

-- mouse binds
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- multimedia (work when locked)
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("@playerctl@ next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("@playerctl@ play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("@playerctl@ play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("@playerctl@ previous"), { locked = true })

hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("@wpctl@ set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("@wpctl@ set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true }
)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("@wpctl@ set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("@wpctl@ set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("@brightnessctl@ s 10%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("@brightnessctl@ s 10%-"), { locked = true, repeating = true })
