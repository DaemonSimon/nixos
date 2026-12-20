-- Window and workspace rules
local suppressMaximizeRule = hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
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
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

-- Scratchpads are never visible in a screen share or recording: every window on a
-- special workspace (s[true], e.g. special:magic) is drawn as a black rectangle in
-- the captured image, locally it looks normal. Dynamic rule, so it also applies to
-- windows moved there later (SUPER + SHIFT + S). Side effect: screenshots taken
-- with grim/hyprshot show the scratchpad black as well.
hl.window_rule({
    name            = "hide-scratchpad-from-capture",
    match           = { workspace = "s[true]" },
    no_screen_share = true,
})

-- Roblox (Sober). confine_pointer keeps the mouse inside the window, so
-- camera turns and fast flicks don't slide onto the side monitors.
-- Keyboard binds still work, e.g. SUPER + number to leave the workspace.
-- idle_inhibit = "focus": no screen blanking/lock while you play with a
-- controller. The window opens on the main 180 Hz monitor.
-- immediate: frames go to the screen as soon as they are done instead of
-- waiting for the next vsync, which is what made the mouse feel delayed.
-- Needs general.allow_tearing (appearance.lua) and only kicks in while the
-- window is fullscreen (F11 in Roblox, or SUPER + F11). Side effect: possible
-- tear lines when Roblox renders faster than 180 FPS; delete the line to go
-- back to vsync.
hl.window_rule({
    name            = "roblox",
    match           = { class = "org\\.vinegarhq\\.Sober" },
    confine_pointer = true,
    idle_inhibit    = "focus",
    monitor         = "DP-2",
    immediate       = true,
})

-- File picker (yazi in kitty, opened by browser upload/save dialogs)
hl.window_rule({
    name   = "file-chooser",
    match  = { class = "file_chooser" },
    float  = true,
    size   = "1200 750",
    center = true,
})
