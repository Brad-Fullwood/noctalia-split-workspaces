# Split Workspaces

A [noctalia](https://github.com/noctalia-dev/noctalia-shell) bar plugin that gives
each monitor its **own workspace numbering, starting at 1**.

It's the bar-side companion to Hyprland's
[split-monitor-workspaces](https://github.com/Duckonaut/split-monitor-workspaces):
that layout gives every monitor an independent set of workspaces, but because
Hyprland workspace IDs are global, noctalia's built-in Workspace widget shows them
as `1-10`, `11-20`, `21-30` across three monitors. This widget shows only the
workspaces on the monitor it's drawn on and renumbers them `1..N` for display, while
still focusing the real (global) workspace — so every monitor's bar reads `1, 2, 3 …`.

It reuses noctalia's own `WorkspacePill`, so it looks identical to the stock widget,
and it touches **no system files** — it's a regular plugin that survives noctalia
updates.

## Features

- Per-monitor workspace pills, numbered `1..N` on every screen.
- Click a pill to focus that workspace; scroll over the widget to cycle the
  workspaces **on that monitor only**.
- Honours the usual Workspace widget settings (label mode, pill size, colours,
  scroll wheel, hide-unoccupied, …).

## Requirements

- noctalia-shell ≥ 4.5.0
- Hyprland with [split-monitor-workspaces](https://github.com/Duckonaut/split-monitor-workspaces)
  (or any setup where each monitor owns a contiguous block of workspace IDs).

## Install

Clone into your noctalia plugins directory:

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

## How it works

The widget builds its model from `CompositorService.workspaces`, keeps only the
entries whose `output` matches its screen, sorts them by real workspace ID, and
assigns each a 1-based `idx`. `WorkspacePill` renders that `idx`, while the model
keeps the real workspace `name`, which `CompositorService.switchToWorkspace()` uses
to focus the correct global workspace. Nothing in noctalia's source is modified.

## License

MIT
