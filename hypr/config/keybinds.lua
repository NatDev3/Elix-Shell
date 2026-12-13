local mod = mainMod or "SUPER"
local ipc = "quickshell ipc call "

-- Apps
hl.bind(mod .. " + RETURN", hl.dsp.exec_cmd(terminal or "kitty"))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(fileManager or "thunar"))
hl.bind(mod .. " + F", hl.dsp.exec_cmd(browser or "firefox"))

-- Elix panels use Quickshell's IPC handlers.
local panels = {
  { key = "D", target = "launcher" },
  { key = "M", target = "media" },
  { key = "P", target = "powermenu" },
  { key = "V", target = "volume" },
  { key = "W", target = "wifi" },
  { key = "Y", target = "bluetooth" },
  { key = "K", target = "calendar" },
  { key = "N", target = "notifcenter" },
  { key = "SHIFT + P", target = "powerprofile" },
}

for _, panel in ipairs(panels) do
  hl.bind(mod .. " + " .. panel.key,
    hl.dsp.exec_cmd(ipc .. panel.target .. " toggle"))
end

-- Window control: arrows for focus, Ctrl+arrows for moving, Shift+arrows for resizing.
local directions = {
  { key = "Left", dir = "left", short = "l", x = -40, y = 0 },
  { key = "Down", dir = "down", short = "d", x = 0, y = 40 },
  { key = "Up", dir = "up", short = "u", x = 0, y = -40 },
  { key = "Right", dir = "right", short = "r", x = 40, y = 0 },
}

for _, item in ipairs(directions) do
  hl.bind(mod .. " + " .. item.key, hl.dsp.focus({ direction = item.dir }))
  hl.bind(mod .. " + CTRL + " .. item.key, hl.dsp.window.move({ direction = item.short }))
  hl.bind(mod .. " + SHIFT + " .. item.key,
    hl.dsp.window.resize({ x = item.x, y = item.y, relative = true }),
    { repeating = true })
end

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + ALT + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
hl.bind(mod .. " + CTRL + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Workspaces 1–10 (0 selects workspace 10), with matching window-move keys.
for i = 1, 10 do
  local key = tostring(i % 10)
  hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }))
  hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Elix screenshot controls.
hl.bind("Print", hl.dsp.exec_cmd(ipc .. "screenshot region save"), { locked = true })
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(ipc .. "screenshot region edit"), { locked = true })
hl.bind("SUPER + Print", hl.dsp.exec_cmd(ipc .. "screenshot fullscreen save"), { locked = true })
hl.bind("SUPER + SHIFT + Print", hl.dsp.exec_cmd(ipc .. "screenshot fullscreen edit"), { locked = true })

-- Media keys and volume controls.
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true, locked = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true, locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
