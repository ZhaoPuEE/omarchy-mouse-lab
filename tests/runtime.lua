-- Run from the repository root with lua tests/runtime.lua (Lua 5.2+).
local function eq(actual, expected, context)
  if actual ~= expected then
    error(("%s: expected %s, got %s"):format(context or "value", tostring(expected), tostring(actual)), 2)
  end
end

local function profiles()
  return {
    pro = {
      names = {"pro-usb", "pro-radio"}, profile = "flat", scroll = 1,
      natural = false, hop = true, buttons = {{{"CTRL+C", 0}}, {}, false},
    },
    g304 = {
      names = {"g304"}, profile = "adaptive", scroll = 0.75,
      natural = true, hop = false, buttons = {{{"ALT+V", 0}}, false, {{"F8", 0}}},
    },
  }
end

-- Each case gets fresh modules. Only the two source files use the host loader.
local function runtime(data, active, legacy)
  local r = {data = data or profiles(), binds = {}, devices = {}, events = {}, errors = {}}
  local hl, o, listeners = {dsp = {}}, {}, {}
  r.hl, r.o = hl, o
  local root = "/mock/.config/omarchy-mouse-lab/"
  local env = {
    hl = hl, o = o, type = type, pairs = pairs, ipairs = ipairs, pcall = pcall,
    math = math, table = table, tonumber = tonumber, tostring = tostring, error = error,
    print = function(msg) table.insert(r.errors, msg) end,
    os = {getenv = function(key) eq(key, "HOME") return "/mock" end},
    io = {open = function(path, mode)
      eq(path, root .. "legacy-keys")
      eq(mode, "r")
      if legacy then return {close = function() end} end
      return nil
    end},
    dofile = function(path)
      eq(path, root .. "lab.lua")
      if r.read_error then error("mock read failure") end
      return r.data
    end,
    require = function(name)
      eq(name, "hypr.oml-capture")
      return r.registry
    end,
  }

  function hl.bind(key, callback, options)
    local binding = {key = key, callback = callback, options = options or {}}
    table.insert(r.binds, binding)
    return binding
  end
  function o.bind(shortcut)
    local result = hl.bind(shortcut.keys, shortcut.action, shortcut.options)
    if shortcut.fail then error("mock bind failure") end
    return result
  end
  function r.mouse(name, code, release)
    local count = 0
    for _, b in ipairs(r.binds) do
      local opts = b.options
      if b.key == "mouse:" .. code and (opts.release or false) == (release or false) then
        eq(opts.dont_inhibit, true, b.key)
        eq(opts.non_consuming or false, false, b.key .. " must consume")
        eq(opts.device.inclusive, true, b.key)
        for _, allowed in ipairs(opts.device.list) do
          if name == allowed then
            count = count + 1
            b.callback()
          end
        end
      end
    end
    return count
  end
  function hl.device(settings) table.insert(r.devices, settings) end
  function hl.on(event, callback) listeners[event] = callback end
  function hl.get_active_window() return active end
  function r.focus(window)
    active = window
    listeners["window.active"](window)
  end

  -- Virtual milliseconds. For equal deadlines, run callbacks in registration order.
  local now, timers = 0, {}
  function hl.timer(callback, options)
    eq(options.type, "oneshot", "timer type")
    assert(options.timeout >= 0, "negative timeout")
    table.insert(timers, {at = now + options.timeout, run = callback})
  end
  function r.drain()
    local steps = 0
    while #timers > 0 do
      steps = steps + 1
      assert(steps <= 1000, "timer loop")
      local first = 1
      for i = 2, #timers do
        if timers[i].at < timers[first].at then first = i end
      end
      local timer = table.remove(timers, first)
      now = timer.at
      timer.run()
    end
    eq(#r.errors, 0, r.errors[1] or "runtime errors")
  end
  function r.record(action)
    table.insert(r.events, now .. " " .. action)
  end
  function hl.dsp.send_key_state(key) return {send = key} end
  function hl.dispatch(action)
    if action.send then
      local k = action.send
      r.record(k.state .. " [" .. k.mods .. "] " .. k.key)
    else
      r.dispatched = action
      r.record("dispatch")
    end
  end
  function r.trace(expected)
    eq(table.concat(r.events, ", "), expected, "event trace")
  end

  r.registry = assert(loadfile("integration/oml-capture.lua", "t", env))()
  r.hub = assert(loadfile("integration/oml.lua", "t", env))()
  return r
end

local passed, failed = 0, 0
local function test(name, body)
  local ok, message = xpcall(body, debug.traceback)
  if ok then
    passed = passed + 1
    print("ok - " .. name)
  else
    failed = failed + 1
    print("FAIL - " .. name .. "\n" .. message)
  end
end

test("G5 filters both device aliases and isolates overlapping button codes", function()
  local r = runtime()
  r.hub.start()
  eq(#r.binds, 8, "press/release bindings")
  eq(r.mouse("unknown", 276), 0)
  eq(r.mouse("pro-usb", 276), 1)
  eq(r.mouse("pro-radio", 276), 1)
  eq(r.mouse("g304", 276), 1)
  eq(r.mouse("pro-usb", 276, true), 1)
  r.drain()
  r.trace("0 down [CTRL] C, 0 down [CTRL] C, 0 down [ALT] V, " ..
          "38 up [CTRL] C, 38 up [CTRL] C, 38 up [ALT] V")
end)

test("native buttons have no binds, disabled buttons consume both edges silently", function()
  local r = runtime()
  r.hub.start()
  for _, release in ipairs({false, true}) do
    eq(r.mouse("pro-radio", 274, release), 0, "native G3")
    eq(r.mouse("g304", 275, release), 0, "native G4")
    eq(r.mouse("pro-radio", 275, release), 1, "disabled G4")
  end
  r.drain()
  r.trace("")
end)

test("standalone F8 waits for its matching release and fires once", function()
  local data = profiles()
  data.pro.buttons[3] = {{"F8", 0}}
  local r = runtime(data)
  r.hub.start()
  eq(r.mouse("g304", 274), 1)
  eq(r.mouse("pro-usb", 274, true), 1)
  r.drain()
  r.trace("")
  eq(r.mouse("g304", 274, true), 1)
  r.mouse("g304", 274, true)
  r.drain()
  r.trace("0 down [] F8, 38 up [] F8")
end)

test("macro respects the 65 ms floor, longer delays and busy guard", function()
  local data = profiles()
  data.pro.buttons[1] = {{"CTRL+SHIFT+K", 5}, {"B", 120}, {"F8", 0}}
  local r = runtime(data)
  r.hub.start()
  r.mouse("pro-usb", 276)
  r.mouse("pro-usb", 276)
  r.trace("0 down [CTRL SHIFT] K")
  r.drain()
  r.trace("0 down [CTRL SHIFT] K, 38 up [CTRL SHIFT] K, 65 down [] B, " ..
          "103 up [] B, 185 down [] F8, 223 up [] F8")
end)

test("hot refresh changes actions and disabled slots without rebinding", function()
  local r = runtime()
  r.hub.start()
  local next_data = profiles()
  next_data.pro.buttons = {{}, {{"SUPER+X", 0}}, false}
  r.data = next_data
  eq(r.hub.refresh(), "oml-ok")
  eq(#r.binds, 8)
  eq(#r.devices, 3, "unchanged wheels")
  r.mouse("pro-usb", 276)
  r.mouse("pro-usb", 275)
  r.drain()
  r.trace("0 down [SUPER] X, 38 up [SUPER] X")
end)

local function rejected(change, status)
  local r = runtime()
  r.hub.start()
  r.data = profiles()
  r.data.pro.buttons[1] = {{"Z", 0}}
  r.data.pro.scroll = 2
  change(r)
  eq(r.hub.refresh(), status)
  eq(#r.binds, 8)
  eq(#r.devices, 3)
  r.mouse("pro-usb", 276)
  r.drain()
  r.trace("0 down [CTRL] C, 38 up [CTRL] C")
end

test("membership and alias changes require reload and preserve old mappings", function()
  rejected(function(r) r.data.a7 = {names = {"a7"}, buttons = {false, false, false}} end, "reload")
  rejected(function(r) r.data.g304 = nil end, "reload")
  rejected(function(r) r.data.pro.names[2] = "new-radio" end, "reload")
end)

test("entering or leaving native mode requires reload", function()
  rejected(function(r) r.data.pro.buttons[2] = false end, "reload")
  rejected(function(r) r.data.pro.buttons[3] = {} end, "reload")
end)

test("fresh module after reload binds the new alias and drops native slots", function()
  local old = runtime()
  old.hub.start()
  local updated = profiles()
  updated.pro.names[2] = "new-radio"
  updated.pro.buttons = {false, false, {{"ALT+T", 0}}}
  old.data = updated
  eq(old.hub.refresh(), "reload")
  local r = runtime(updated)
  r.hub.start()
  for _, release in ipairs({false, true}) do
    eq(r.mouse("pro-radio", 274, release), 0, "removed alias")
    eq(r.mouse("new-radio", 276, release), 0, "now native")
    eq(r.mouse("new-radio", 274, release), 1, "new mapping")
  end
  r.drain()
  r.trace("0 down [ALT] T, 38 up [ALT] T")
end)

test("unreadable and non-table profiles preserve the running configuration", function()
  rejected(function(r) r.read_error = true end, "invalid")
  rejected(function(r) r.data = "bad" end, "invalid")
end)

-- Profiles are enumerated with pairs, so compare each batch by device name.
local function wheels(r, expected)
  for _, d in ipairs(r.devices) do
    local want = assert(expected[d.name], "unexpected or duplicate device " .. d.name)
    eq(d.natural_scroll, want[1], d.name .. " natural_scroll")
    eq(d.accel_profile, want[2], d.name .. " accel_profile")
    eq(d.scroll_factor, want[3], d.name .. " scroll_factor")
    expected[d.name] = nil
  end
  eq(next(expected), nil, "missing device")
  r.devices = {}
end

test("HopToDesk flips only opted-in devices and restores on focus loss", function()
  local r = runtime()
  local function check(natural)
    wheels(r, {
      ["pro-usb"] = {natural, "flat", 1}, ["pro-radio"] = {natural, "flat", 1},
      g304 = {true, "adaptive", 0.75},
    })
  end
  r.hub.start()
  check(false)
  r.focus({class = "hoptodesk"})
  check(true)
  r.focus({class = "hoptodesk"})
  wheels(r, {})
  r.focus({class = "terminal"})
  check(false)
  r.focus({class = "hoptodesk"})
  check(true)
  r.focus(nil)
  check(false)
end)

test("initial remote focus survives a targeted wheel refresh", function()
  local r = runtime(profiles(), {class = "hoptodesk"})
  r.hub.start()
  eq(#r.devices, 6, "initial and remote batches")
  local initial = r.devices
  r.devices = {initial[4], initial[5], initial[6]}
  wheels(r, {
    ["pro-usb"] = {true, "flat", 1}, ["pro-radio"] = {true, "flat", 1},
    g304 = {true, "adaptive", 0.75},
  })
  r.data = profiles()
  r.data.g304.hop = true
  eq(r.hub.refresh(), "oml-ok")
  wheels(r, {g304 = {false, "adaptive", 0.75}})
  r.data = profiles()
  local p = r.data.g304
  p.hop, p.scroll, p.profile = true, 2, "flat"
  eq(r.hub.refresh(), "oml-ok")
  wheels(r, {g304 = {false, "flat", 2}})
  r.focus(nil)
  wheels(r, {
    ["pro-usb"] = {false, "flat", 1}, ["pro-radio"] = {false, "flat", 1},
    g304 = {true, "flat", 2},
  })
end)

test("capture resolves Omarchy functions and dispatchers, skipping non-consuming binds", function()
  local data = profiles()
  data.pro.buttons[1] = {{"CTRL+SUPER+1", 65}, {"SHIFT+0", 90}, {"ALT+R", 0}}
  local r = runtime(data)
  local original, bind = r.o.bind, r.hl.bind
  local uninstall = r.registry.install()
  local action = {}
  r.o.bind({keys = "super control code:10", action = function() r.record("callback") end})
  eq(r.hl.bind, bind, "restore hl.bind")
  r.o.bind({keys = "shift + code:19", action = action})
  eq(r.binds[2].callback, action, "forward original binding")
  r.o.bind({keys = "ALT+R", action = action, options = {non_consuming = true}})
  uninstall()
  eq(r.o.bind, original, "restore o.bind")
  r.o.bind({keys = "SHIFT+0", action = function() error("outside capture") end})
  r.hub.start()
  r.mouse("pro-radio", 276)
  r.drain()
  eq(r.dispatched, action, "resolved dispatcher identity")
  r.trace("0 callback, 65 dispatch, 155 down [ALT] R, 193 up [ALT] R")
end)

test("failed Omarchy binding restores hl.bind and propagates the error", function()
  local r = runtime()
  local bind = r.hl.bind
  local uninstall = r.registry.install()
  local ok, err = pcall(r.o.bind, {keys = "A", action = {}, fail = true})
  eq(ok, false)
  assert(tostring(err):find("mock bind failure", 1, true), tostring(err))
  eq(r.hl.bind, bind)
  uninstall()
end)

test("legacy keycode aliases are also device-scoped", function()
  local r = runtime(nil, nil, true)
  r.hub.start()
  local found = false
  for _, b in ipairs(r.binds) do
    if b.key == "code:192" then
      found = true
      eq(b.options.device.inclusive, true)
      eq(b.options.device.list[1], "pro-usb")
      eq(b.options.device.list[2], "pro-radio")
    end
  end
  eq(found, true)
end)

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
