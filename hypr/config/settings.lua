-- Restrained window chrome complements Elix's compact status bar.
hl.config({
  general = {
    layout = "dwindle",
    border_size = 2,
    gaps_in = 5,
    gaps_out = 8,
    float_gaps = 8,
    resize_on_border = true,
    extend_border_grab_area = 12,
    col = {
      active_border = 0xff5d737b,
      inactive_border = 0xffc5c9cb,
    },
  },

  decoration = {
    rounding = 8,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    blur = {
      enabled = true,
      size = 6,
      passes = 2,
      new_optimizations = true,
    },
    shadow = {
      enabled = true,
      range = 12,
      render_power = 2,
      color = 0x33000000,
      offset = "0 4",
    },
  },

  input = {
    accel_profile = "flat",
    follow_mouse = 1,
    touchpad = {
      natural_scroll = true,
      disable_while_typing = true,
    },
  },

  misc = {
    focus_on_activate = false,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
  },
})

hl.curve("elixEase", { type = "bezier", points = { { 0.2, 0.8 }, { 0.2, 1.0 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 4, bezier = "elixEase", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "elixEase", style = "fade" })
hl.animation({ leaf = "layers", enabled = true, speed = 3, bezier = "elixEase", style = "fade" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "elixEase" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "elixEase", style = "slidefade 12%" })
