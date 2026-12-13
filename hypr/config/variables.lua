-- Keep the modifier, app choices, and Elix shell path in one place.
mainMod = "SUPER"
terminal = "kitty"
fileManager = "thunar"
browser = "firefox"

-- Point this at the checked-out project shell for development, or let it use
-- the installed Elix config at ~/.config/elix/shell.qml.
elixShellPath = os.getenv("ELIX_SHELL_PATH")
if not elixShellPath or elixShellPath == "" then
  elixShellPath = os.getenv("HOME") .. "/.config/elix/shell.qml"
end
