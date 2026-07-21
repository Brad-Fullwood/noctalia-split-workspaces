-- Optional Hyprland 0.55+ integration for noctalia-split-workspaces.
--
-- This module owns the compositor half of the experience: independent
-- per-monitor workspaces, vertical workspace navigation/animation, and an
-- optional horizontal scrolling window layout. Machine-specific values remain
-- in the caller's config.

local M = {}

local function value_or(options, key, fallback)
    local value = options[key]
    if value == nil then return fallback end
    return value
end

local function add_dependency_path(path)
    if path == nil or path == "" then
        error("split_workspaces.setup: split_monitor_workspaces_path is required")
    end
    package.path = package.path .. ";" .. path .. "/?.lua"
end

function M.setup(options)
    options = options or {}

    add_dependency_path(options.split_monitor_workspaces_path)
    local smw = require("split-monitor-workspaces")

    local main_mod = value_or(options, "main_mod", "SUPER")
    local workspace_count = value_or(options, "workspace_count", 10)
    local vertical_workspaces = value_or(options, "vertical_workspaces", true)
    local bind_workspace_wheel = value_or(options, "bind_workspace_wheel", true)
    local reverse_workspace_wheel = value_or(options, "reverse_workspace_wheel", false)
    local bind_workspace_numbers = value_or(options, "bind_workspace_numbers", true)
    local bind_workspace_navigation = value_or(options, "bind_workspace_navigation", true)
    local bind_window_to_workspace = value_or(options, "bind_window_to_workspace", true)
    local horizontal_window_scrolling = value_or(options, "horizontal_window_scrolling", false)
    local bind_window_navigation = value_or(options, "bind_window_navigation", horizontal_window_scrolling)

    smw.setup({
        workspace_count = workspace_count,
        monitor_priority = value_or(options, "monitor_priority", {}),
        max_workspaces = value_or(options, "max_workspaces", {}),
        keep_focused = value_or(options, "keep_focused", true),
        enable_persistent_workspaces = value_or(options, "persistent_workspaces", true),
        enable_wrapping = value_or(options, "workspace_wrapping", false),
        link_monitors = value_or(options, "link_monitors", false),
    })

    if bind_workspace_numbers then
        for i = 1, smw.get_amount_of_workspaces() do
            local key = i % 10
            hl.bind(main_mod .. " + " .. key,         smw.workspace(tostring(i)))
            hl.bind(main_mod .. " + SHIFT + " .. key, smw.move_to_workspace(tostring(i)))
            hl.bind(main_mod .. " + ALT + " .. key,   smw.move_to_workspace_silent(tostring(i)))
        end
    end

    if bind_workspace_wheel then
        if reverse_workspace_wheel then
            hl.bind(main_mod .. " + mouse_down", smw.cycle_workspaces("prev"))
            hl.bind(main_mod .. " + mouse_up",   smw.cycle_workspaces("next"))
        else
            hl.bind(main_mod .. " + mouse_down", smw.cycle_workspaces("next"))
            hl.bind(main_mod .. " + mouse_up",   smw.cycle_workspaces("prev"))
        end
    end

    if bind_workspace_navigation then
        if vertical_workspaces then
            hl.bind(main_mod .. " + CONTROL + Down", smw.workspace("+1"))
            hl.bind(main_mod .. " + CONTROL + Up",   smw.workspace("-1"))
        else
            hl.bind(main_mod .. " + CONTROL + Right", smw.workspace("+1"))
            hl.bind(main_mod .. " + CONTROL + Left",  smw.workspace("-1"))
        end
    end

    if bind_window_to_workspace then
        if vertical_workspaces then
            hl.bind(main_mod .. " + CONTROL + SHIFT + Down", hl.dsp.window.move({ workspace = "r+1" }))
            hl.bind(main_mod .. " + CONTROL + SHIFT + Up",   hl.dsp.window.move({ workspace = "r-1" }))
        else
            hl.bind(main_mod .. " + CONTROL + SHIFT + Right", hl.dsp.window.move({ workspace = "r+1" }))
            hl.bind(main_mod .. " + CONTROL + SHIFT + Left",  hl.dsp.window.move({ workspace = "r-1" }))
        end
    end

    local empty_workspace_key = value_or(options, "empty_workspace_key", "E")
    if empty_workspace_key ~= false and empty_workspace_key ~= "" then
        hl.bind(main_mod .. " + CONTROL + " .. empty_workspace_key, smw.workspace("empty"))
    end

    local grab_rogue_windows_key = value_or(options, "grab_rogue_windows_key", "G")
    if grab_rogue_windows_key ~= false and grab_rogue_windows_key ~= "" then
        hl.bind(main_mod .. " + SHIFT + " .. grab_rogue_windows_key, smw.grab_rogue_windows())
    end

    if vertical_workspaces and value_or(options, "vertical_workspace_animation", true) then
        local curve_name = "splitWorkspacesQuick"
        hl.curve(curve_name, { type = "bezier", points = { {0.15, 0}, {0.1, 1} } })
        hl.animation({
            leaf = "workspaces",
            enabled = true,
            speed = value_or(options, "workspace_animation_speed", 5),
            bezier = curve_name,
            style = "slidevert",
        })
    end

    if horizontal_window_scrolling then
        hl.config({
            general = {
                layout = "scrolling",
            },
            scrolling = {
                direction = value_or(options, "new_window_direction", "right"),
                column_width = value_or(options, "column_width", 0.5),
                explicit_column_widths = value_or(options, "column_widths", "0.333, 0.5, 0.667, 1.0"),
                focus_fit_method = value_or(options, "focus_fit_method", 1),
                follow_focus = value_or(options, "follow_window_focus", true),
                follow_min_visible = value_or(options, "follow_min_visible", 0.4),
                fullscreen_on_one_column = value_or(options, "fullscreen_on_one_column", false),
                wrap_focus = value_or(options, "window_focus_wrapping", false),
                wrap_swapcol = value_or(options, "window_swap_wrapping", false),
            },
        })

        if bind_window_navigation then
            hl.bind(main_mod .. " + Left",  hl.dsp.focus({ direction = "left" }))
            hl.bind(main_mod .. " + Right", hl.dsp.focus({ direction = "right" }))
            hl.bind(main_mod .. " + Up",    hl.dsp.focus({ direction = "up" }))
            hl.bind(main_mod .. " + Down",  hl.dsp.focus({ direction = "down" }))
            hl.bind(main_mod .. " + SHIFT + Right", hl.dsp.window.move({ direction = "r" }))
            hl.bind(main_mod .. " + SHIFT + Left",  hl.dsp.window.move({ direction = "l" }))
            hl.bind(main_mod .. " + SHIFT + Up",    hl.dsp.window.move({ direction = "u" }))
            hl.bind(main_mod .. " + SHIFT + Down",  hl.dsp.window.move({ direction = "d" }))
        end

        hl.bind(main_mod .. " + minus",         hl.dsp.layout("colresize -conf"))
        hl.bind(main_mod .. " + equal",         hl.dsp.layout("colresize +conf"))
        hl.bind(main_mod .. " + SHIFT + minus", hl.dsp.layout("colresize -0.1"))
        hl.bind(main_mod .. " + SHIFT + equal", hl.dsp.layout("colresize +0.1"))
        hl.bind(main_mod .. " + M",             hl.dsp.layout("fit active"))
        hl.bind(main_mod .. " + SHIFT + M",     hl.dsp.layout("fit expand"))
        hl.bind(main_mod .. " + BracketLeft",   hl.dsp.layout("consume_or_expel prev"))
        hl.bind(main_mod .. " + BracketRight",  hl.dsp.layout("consume_or_expel next"))
        hl.bind(main_mod .. " + G",             hl.dsp.layout("promote"))
        hl.bind(main_mod .. " + Comma",         hl.dsp.layout("move -col"))
        hl.bind(main_mod .. " + SHIFT + Comma", hl.dsp.layout("move +col"))

        if value_or(options, "bind_horizontal_mouse_wheel", true) then
            if value_or(options, "reverse_horizontal_mouse_wheel", false) then
                hl.bind(main_mod .. " + mouse_right", hl.dsp.layout("move +col"))
                hl.bind(main_mod .. " + mouse_left",  hl.dsp.layout("move -col"))
            else
                hl.bind(main_mod .. " + mouse_right", hl.dsp.layout("move -col"))
                hl.bind(main_mod .. " + mouse_left",  hl.dsp.layout("move +col"))
            end
        end
    end

    return smw
end

return M
