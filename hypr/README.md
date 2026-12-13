# Elix Hyprland config

This folder contains a modular Hyprland Lua config for this Elix Quickshell project. It stays in the repository as a source config and does not edit or install anything in your home directory.

## Use it

Copy `hypr/` to `~/.config/hypr/`. Hyprland 0.55 and newer reads `hyprland.lua` in Lua format. The config starts Elix with `quickshell` and calls Elix panel IPC handlers for the launcher, media, power, volume, Wi-Fi, Bluetooth, calendar, notifications, and power profile panels.

By default, autostart expects the installed shell at `~/.config/elix/shell.qml`. To run the checkout directly while developing, export `ELIX_SHELL_PATH` with the path to this project's `shell.qml` before launching Hyprland.

The default monitor rule uses each display's preferred mode and automatic placement/scale. For fixed monitor settings, copy `config/monitors.local.example.lua` to `config/monitors.local.lua` and edit the output values. That personal file is git-ignored.

## Key map

| Shortcut | Action |
| --- | --- |
| Super + Return / E / F | Terminal / file manager / browser |
| Super + D | Elix launcher |
| Super + M / P | Media / power menu |
| Super + Shift + P | Power profile panel |
| Super + V / W / Y | Volume / Wi-Fi / Bluetooth panels |
| Super + K / N | Calendar / notifications |
| Super + Arrow | Focus window |
| Super + Ctrl + Arrow | Move window |
| Super + Shift + Arrow | Resize window |
| Super + 1–0 | Switch workspace 1–10 |
| Super + Shift + 1–0 | Move window to workspace 1–10 |
| Print / Shift + Print | Select screenshot / edit screenshot |
| Super + Print / Super + Shift + Print | Full screenshot / full screenshot editor |

Set the terminal, file manager, and browser in `config/variables.lua` to match your installed apps. The defaults are Kitty, Thunar, and Firefox.
