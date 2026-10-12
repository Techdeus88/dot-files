local wezterm = require 'wezterm'

local config = wezterm.config_builder()

config.initial_cols = 160
config.initial_rows = 42

config.font = wezterm.font 'MesloLGL Nerd Font Mono'
config.font_size = 13
config.color_scheme = 'Batman'

return config
