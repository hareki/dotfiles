-- The Spotlight key (F4 without fn) => Tinycast. macOS binds it to a hidden system shortcut that
-- System Settings does not list, so this deletes the press before Spotlight gets it.
local SPOTLIGHT_KEY = 177

local event = hs.eventtap.event
local M = {}

-- Kept on the module, which package.loaded holds: Hammerspoon stops a collected tap
M.tap = hs.eventtap
  .new({ event.types.keyDown }, function(press)
    if press:getKeyCode() ~= SPOTLIGHT_KEY then
      return false
    end
    if press:getProperty(event.properties.keyboardEventAutorepeat) == 0 then
      -- -g leaves the app in front active
      hs.task.new('/usr/bin/open', nil, { '-g', 'tinycast://' }):start()
    end
    return true
  end)
  :start()

return M
