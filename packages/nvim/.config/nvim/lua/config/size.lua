--- @class config.size.Dimensions
--- @field MIN_HEIGHT? number
--- @field MIN_WIDTH? number
--- @field HEIGHT number
--- @field WIDTH number

--- @alias config.size.FloatPreset 'lg' | 'vertical_md' | 'vertical_sm' | 'sm' | 'input'

--- @class config.size
local M = {}

M.float = {
  lg = {
    WIDTH = 0.75,
    HEIGHT = 0.75,
    MIN_WIDTH = 90,
    MIN_HEIGHT = 15,
  },

  vertical_md = {
    WIDTH = 0.6,
    HEIGHT = 0.8,
    MIN_WIDTH = 85,
    MIN_HEIGHT = 15,
  },

  vertical_sm = {
    WIDTH = 0.45,
    HEIGHT = 0.8,
    MIN_WIDTH = 65,
    MIN_HEIGHT = 15,
  },

  sm = {
    WIDTH = 0.35,
    HEIGHT = 0.35,
    MIN_WIDTH = 60,
    MIN_HEIGHT = 10,
  },

  input = { -- Fixed size: no screen share, only the minimums
    WIDTH = 0,
    HEIGHT = 0,
    MIN_WIDTH = 60,
    MIN_HEIGHT = 1,
  },
}

M.side_preview = {
  WIDTH = 0.5,
  HEIGHT = 0.7,
  MIN_WIDTH = 80,
  MIN_HEIGHT = 15,
}

M.side_panel = {
  sm = {
    WIDTH = 0.3,
    MIN_WIDTH = 35,
  },
  md = {
    WIDTH = 0.35,
    MIN_WIDTH = 40,
  },
}

M.inline_popup = {
  MAX_HEIGHT = 0.5,
  MAX_WIDTH = 0.5,
}

return M
