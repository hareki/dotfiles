-- The gesture and key bindings, loaded through init.lua under a fake `hs`.
--
--   nvim --clean -l packages/hammerspoon/tests/bindings.lua
--
-- Fake events report landed and lifted fingers only on their first conversion, and taps see each
-- event newest first, so a misordered read or a second tap fails here the way it fails live.

local tests = arg[0]:match('(.*)/') or '.'
local config = tests .. '/../.hammerspoon'
package.path = config .. '/?.lua;' .. package.path

local KEY_DOWN, GESTURE, SMART_MAGNIFY = 10, 29, 32
local AUTOREPEAT = 8
local SPOTLIGHT_KEY, F4 = 177, 118

local failures = 0
local state

local function check(name, ok)
  if not ok then
    failures = failures + 1
  end
  io.stdout:write((ok and 'PASS ' or 'FAIL ') .. name .. '\n')
end

--- Loads init.lua afresh; `smart_zoom` is what `defaults` prints for the Smart zoom setting.
local function load_config(smart_zoom)
  state = { taps = {}, strokes = {}, alerts = {}, deleted = {}, launches = {}, now = 1000 }
  _G.hs = {
    execute = function(command)
      state.execute = command
      return smart_zoom or '1\n'
    end,
    alert = {
      show = function(_, seconds)
        table.insert(state.alerts, seconds)
      end,
    },
    task = {
      new = function(path, _, arguments)
        return {
          start = function()
            table.insert(state.launches, path .. ' ' .. table.concat(arguments, ' '))
          end,
        }
      end,
    },
    timer = {
      absoluteTime = function()
        return state.now * 1e9
      end,
    },
    eventtap = {
      event = {
        types = { keyDown = KEY_DOWN, gesture = GESTURE, smartMagnify = SMART_MAGNIFY },
        properties = { keyboardEventAutorepeat = AUTOREPEAT },
      },
      doubleClickInterval = function()
        return 0.5
      end,
      keyStroke = function(modifiers, key, delay)
        local combo = table.concat(modifiers, '+') .. '+' .. key
        table.insert(state.strokes, combo .. ':' .. tostring(delay))
      end,
      new = function(mask, callback)
        local tap = { mask = mask, callback = callback }
        function tap:start()
          self.started = true
          return self
        end
        table.insert(state.taps, tap)
        return tap
      end,
    },
  }
  for name in pairs(package.loaded) do
    if name:find('^gestures%.') or name:find('^keys%.') then
      package.loaded[name] = nil
    end
  end
  dofile(config .. '/init.lua')
end

local function taps_on(event_type)
  local taps = {}
  for _, tap in ipairs(state.taps) do
    for _, watched in ipairs(tap.mask) do
      if watched == event_type then
        table.insert(taps, tap)
      end
    end
  end
  return taps
end

--- Offers `event` to the taps on `event_type`, newest first, until one deletes it.
local function deliver(event_type, event)
  local taps = taps_on(event_type)
  for i = #taps, 1, -1 do
    if taps[i].callback(event) then
      return true
    end
  end
  return false
end

local function hs_touch(touch, phase)
  return {
    identity = tostring(touch.id),
    phase = phase,
    touching = phase ~= 'ended' and phase ~= 'cancelled',
    resting = touch.resting or false,
    normalizedPosition = { x = touch.x, y = touch.y },
  }
end

--- Sends one gesture event whose first conversion reports `touches` ({ id, phase, x, y }).
local function send(ns, touches)
  local first, later = {}, {}
  for _, touch in ipairs(touches) do
    local reported = hs_touch(touch, touch.phase)
    table.insert(first, reported)
    if reported.touching then
      table.insert(later, hs_touch(touch, touch.phase == 'began' and 'stationary' or touch.phase))
    end
  end
  local next_read = first
  local function convert()
    local read = next_read
    next_read = later
    return read
  end
  local event = {
    getType = function(_, specific)
      if specific then
        convert()
        return ns
      end
      return GESTURE
    end,
    getTouches = convert,
  }
  if deliver(GESTURE, event) then
    table.insert(state.deleted, ns)
  end
end

--- Presses `key_code`; returns whether the press was deleted.
local function press(key_code, autorepeat)
  return deliver(KEY_DOWN, {
    getKeyCode = function()
      return key_code
    end,
    getProperty = function(_, property)
      return property == AUTOREPEAT and autorepeat or 0
    end,
  })
end

local function pause(seconds)
  state.now = state.now + seconds
end

--- One contact: fingers land over two events, hold, then lift together.
local function tap(opts)
  opts = opts or {}
  local dx, dy = opts.dx or 0, opts.dy or 0
  local function all(phase, x, y)
    local touches = {}
    for i = 1, opts.fingers or 3 do
      table.insert(touches, { id = i, phase = phase, x = 0.3 + i * 0.1 + x, y = 0.5 + y })
    end
    if opts.resting then
      table.insert(
        touches,
        { id = 'thumb', phase = 'stationary', x = 0.1, y = 0.1, resting = true }
      )
    end
    return touches
  end
  local landing = all('began', 0, 0)
  send(GESTURE, { landing[1] })
  pause(0.02)
  landing[1].phase = 'stationary'
  send(GESTURE, landing)
  pause((opts.duration or 0.1) - 0.02)
  send(GESTURE, all('moved', dx, dy))
  send(GESTURE, all(opts.cancel and 'cancelled' or 'ended', dx, dy))
end

local function strokes_after(fn)
  load_config()
  fn()
  return #state.strokes
end

--- Two contacts 0.2 seconds apart, each built from `tap` options.
local function pair_strokes(first, second)
  return strokes_after(function()
    tap(first)
    pause(0.2)
    tap(second)
  end)
end

-- The tap

load_config()
local gesture_taps = taps_on(GESTURE)
check('one started tap watches gesture events', #gesture_taps == 1 and gesture_taps[1].started)

-- Two-finger double tap

load_config()
send(SMART_MAGNIFY, {})
check('smart zoom sends cmd+w with no key delay', table.concat(state.strokes, ' ') == 'cmd+w:0')
check('smart zoom is deleted', #state.deleted == 1 and state.deleted[1] == SMART_MAGNIFY)
tap()
check('touches are not deleted', #state.deleted == 1)
check(
  'reads the trackpad smart zoom setting',
  state.execute:find('TrackpadTwoFingerDoubleTapGesture', 1, true) ~= nil
)
check('no alert while smart zoom is on', #state.alerts == 0)
load_config('0\n')
check('alert when smart zoom is off', #state.alerts == 1 and state.alerts[1] == 10)
load_config('')
check('no alert when the setting is unreadable', #state.alerts == 0)

-- Three-finger double tap

check(
  'double tap sends cmd+shift+t with no key delay',
  pair_strokes() == 1 and state.strokes[1] == 'cmd+shift+t:0'
)
check('double tap deletes nothing', #state.deleted == 0)
check('single tap does nothing', strokes_after(tap) == 0)
check('pause past the double-click interval does nothing', strokes_after(function()
  tap()
  pause(0.6)
  tap()
end) == 0)
check('the pause ends where the second tap starts', strokes_after(function()
  tap()
  pause(0.4)
  tap({ duration = 0.2 })
end) == 1)
check('a slow first tap does not count', pair_strokes({ duration = 0.5 }, {}) == 0)
check('a slow second tap does not count', pair_strokes({}, { duration = 0.5 }) == 0)
check('a sideways swipe does not count', pair_strokes({}, { dx = 0.1 }) == 0)
check('a vertical swipe does not count', pair_strokes({}, { dy = 0.1 }) == 0)
check('small drift still counts', pair_strokes({ dx = 0.02 }, { dy = 0.02 }) == 1)
check('four-finger double tap does nothing', pair_strokes({ fingers = 4 }, { fingers = 4 }) == 0)
check('a two-finger tap in between breaks the pair', strokes_after(function()
  tap()
  pause(0.1)
  tap({ fingers = 2 })
  pause(0.1)
  tap()
end) == 0)
-- All four fit in one double-click interval, so a pair that outlives its stroke fires again
check('quadruple tap fires twice', strokes_after(function()
  for _ = 1, 4 do
    tap()
    pause(0.05)
  end
end) == 2)
check('a cancelled contact does not count', pair_strokes({}, { cancel = true }) == 0)
check('a resting thumb is ignored', pair_strokes({ resting = true }, { resting = true }) == 1)

-- A recorded trackpad

load_config()
local start = state.now
for _, recorded in ipairs(dofile(tests .. '/fixtures/taps.lua')) do
  state.now = start + recorded.t
  send(recorded.ns, recorded.touches)
end
check(
  'recorded taps send cmd+w, then cmd+shift+t four times',
  table.concat(state.strokes, ' ') == 'cmd+w:0' .. (' cmd+shift+t:0'):rep(4)
)

-- Spotlight key

load_config()
local key_taps = taps_on(KEY_DOWN)
check('one started tap watches key presses', #key_taps == 1 and key_taps[1].started)
check('the Spotlight key never reaches Spotlight', press(SPOTLIGHT_KEY))
check(
  "the Spotlight key opens Tinycast's link in the background",
  table.concat(state.launches, ', ') == '/usr/bin/open -g tinycast://'
)
check('holding it deletes the repeats', press(SPOTLIGHT_KEY, 1))
check('holding it opens the link once', #state.launches == 1)
check('fn+F4 passes through', not press(F4) and #state.launches == 1)

io.stdout:write(failures == 0 and 'ALL PASS\n' or (failures .. ' FAILED\n'))
os.exit(failures == 0 and 0 or 1)
