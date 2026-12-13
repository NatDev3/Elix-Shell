-- Portable fallback: use each display's preferred mode and automatic placement.
-- Put machine-specific output rules in monitors.local.lua (git-ignored).
local ok, err = pcall(require, "./config/monitors.local")
if not ok then
  if not tostring(err):match("monitors%.local") then
    error(err)
  end

  hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = "auto",
  })
end
