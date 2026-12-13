local function shellQuote(value)
  return "'" .. value:gsub("'", "'\\''") .. "'"
end

-- Start this project's Quickshell UI. Override ELIX_SHELL_PATH to run the
-- checkout directly while developing instead of ~/.config/elix/shell.qml.
hl.on("hyprland.start", function()
  hl.exec_cmd("quickshell --no-duplicate --path " .. shellQuote(elixShellPath))
end)
