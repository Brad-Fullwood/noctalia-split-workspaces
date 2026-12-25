# Split Workspaces

A Noctalia v4 (Qt/QML) bar plugin that gives
each monitor its **own workspace numbering, starting at 1**.

It includes the bar widget plus an optional Hyprland integration module built on
[split-monitor-workspaces](https://github.com/Duckonaut/split-monitor-workspaces):
that library gives every monitor an independent set of workspaces, but because
Hyprland workspace IDs are global, noctalia's built-in Workspace widget shows them
as `1-10`, `11-20`, `21-30` across three monitors. This widget shows only the
workspaces on the monitor it's drawn on and renumbers them `1..N` for display, while
still focusing the real (global) workspace — so every monitor's bar reads `1, 2, 3 …`.

Its lightweight pills follow noctalia's workspace colours, sizing and typography
without instantiating the stock widget's full animation stack for every workspace.
No noctalia system files are patched, so updates do not overwrite it.

## Features

- Per-monitor workspace pills, numbered `1..N` on every screen.
- Click a pill to focus that workspace; scroll over the widget to cycle the
  workspaces **on that monitor only**.
- Hover a pill to see window thumbnails for that workspace; click a preview to
  focus that window. Up to four previews fit on one row, with horizontal
  scrolling for larger workspaces. Low-power snapshots are the default, with
  live thumbnails available as an option.
- Plugin settings for hover previews, hover delay, live capture, bar-wheel
  switching, scroll reversal, and wrapping.
- Low idle overhead: monitor-local focus signals avoid Noctalia's noisy global
  workspace refreshes, inactive preview windows are unloaded, and window metadata
  is observed only while a preview exists.
- Optional Hyprland module for vertical workspaces and a horizontal scrolling
  window layout, with all bindings and directions configurable in one call.
- Honours the usual Workspace widget settings (label mode, pill size, colours,
  scroll wheel, hide-unoccupied, …).

## Requirements

- Noctalia v4, version 4.5.0 or later within the v4 series (Quickshell-based shell).
  The native Noctalia v5 is not compatible with QML plugins; see the
  [upstream v5 announcement](https://noctalia.dev/blog/announcing-noctalia-v5).
- Hyprland (the bundled integration targets the Lua configuration API in 0.55+).
- [split-monitor-workspaces](https://github.com/Duckonaut/split-monitor-workspaces)
  for the optional Hyprland integration, or another setup where each monitor
  owns a contiguous block of workspace IDs.

## Install

These installation steps apply to Noctalia v4 only. Clone into your noctalia plugins directory:

```sh
git clone https://github.com/Brad-Fullwood/noctalia-split-workspaces \
  ~/.config/noctalia/plugins/split-workspaces
```

Enable it in **noctalia Settings → Plugins**, then add the **Split Workspaces**
widget to a bar section (and remove the stock *Workspace* widget if present).

Or enable it directly in `~/.config/noctalia/plugins.json`:

```json
"split-workspaces": { "enabled": true }
```

and set the widget id to `plugin:split-workspaces` in the bar section of
`~/.config/noctalia/settings.json`.

Open the gear beside **Split Workspaces** under **Settings → Plugins** to configure
previews and scrolling. Snapshot previews are recommended unless continuously
updating thumbnails are important to you.

## Optional Hyprland integration

`HyprlandIntegration.lua` keeps the compositor behavior in this repository too.
It can configure the per-monitor workspace mapping, vertical workspace animation
and navigation, workspace wheel direction, and Hyprland's horizontal scrolling
window layout.

Add the plugin directory to `package.path` and call it from your Hyprland Lua
configuration. Replace the two paths and monitor names for your machine:

```lua
package.path = package.path .. ";/home/you/.config/noctalia/plugins/split-workspaces/?.lua"

local split_workspaces = require("HyprlandIntegration")

split_workspaces.setup({
    split_monitor_workspaces_path = "/home/you/.config/hypr/plugins/split-monitor-workspaces/lua",
    workspace_count = 10,
    monitor_priority = { "DP-2", "HDMI-A-1", "eDP-1" },

    -- Workspaces move vertically; windows inside each workspace stay on a
    -- horizontal scrolling tape.
    vertical_workspaces = true,
    vertical_workspace_animation = true,
    horizontal_window_scrolling = true,

    -- Set this when your physical wheel direction feels inverted.
    reverse_workspace_wheel = false,
})
```

The integration defaults to `SUPER`, persistent workspaces, no wrapping, number
bindings, `SUPER+CONTROL+Up/Down` workspace navigation, and
`SUPER+CONTROL+SHIFT+Up/Down` window-to-workspace movement. The main options are:

| Option | Default | Purpose |
| --- | --- | --- |
| `vertical_workspaces` | `true` | Use Up/Down for relative workspace navigation. |
| `vertical_workspace_animation` | `true` | Apply a full-height `slidevert` transition. |
| `reverse_workspace_wheel` | `false` | Swap next/previous for `SUPER` + wheel. |
| `workspace_wrapping` | `false` | Wrap compositor workspace cycling at the ends. |
| `horizontal_window_scrolling` | `false` | Enable Hyprland's scrolling layout and column controls. |
| `bind_window_navigation` | follows layout | Bind `SUPER` + arrows and `SUPER+SHIFT` + arrows. |
| `bind_horizontal_mouse_wheel` | `true` | Use `SUPER` + horizontal wheel to move the window tape. |
| `reverse_horizontal_mouse_wheel` | `false` | Reverse horizontal tape movement. |

Do not keep duplicate workspace/layout bindings elsewhere in your Hyprland config;
the last duplicate loaded wins and can make directions appear inconsistent.

## How it works

The widget builds its model from `CompositorService.workspaces`, keeps only the
entries whose `output` matches its screen, sorts them by real workspace ID, and
assigns each a 1-based `idx`. The lightweight pill renders that `idx`, while the
model keeps the real workspace `name`, which `CompositorService.switchToWorkspace()`
uses to focus the correct global workspace. Preview windows are created lazily only
while needed, and their delegates are updated in place to avoid background churn.
Nothing in noctalia's source is modified.

## License

MIT
