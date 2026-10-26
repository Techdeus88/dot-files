local wezterm = require("wezterm")

local config = wezterm.config_builder()

config.initial_cols = 160
config.initial_rows = 42

config.font = wezterm.font_with_fallback({ "MesloLGL Nerd Font Mono", "Packman Icons" })
-- config.font = wezterm.font("terminus-font")
config.font_size = 13
config.color_scheme = "Batman"
-- config.color_scheme = "Poimandres"
-- config.color_scheme = "Techbase"

return config
