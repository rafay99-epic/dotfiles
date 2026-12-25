-- =============================================================================
-- Hammerspoon — monitor navigation
-- =============================================================================
-- macOS has no built-in shortcut to move keyboard focus between displays.
-- This adds one. Native Spaces are untouched, so Cmd+1..7 (Switch to Desktop
-- 1..7, see bin/fix-space-hotkeys) keeps working alongside it.
--
--   Ctrl+Cmd+Left/Right         focus the monitor left/right of the current one
--   Ctrl+Cmd+Shift+Left/Right   throw the focused window to that monitor
--
-- Modifier choice: Cmd+Opt+arrows is tab switching in Chrome/Brave and
-- Ctrl+Opt+arrows is already Rectangle's window halves. Ctrl+Cmd is free.

local function neighbour(screen, dir)
  return dir == "right" and screen:next() or screen:previous()
end

-- Move focus (and the pointer, so the cursor doesn't get stranded).
local function focusMonitor(dir)
  local cur  = hs.screen.mainScreen()
  local dest = neighbour(cur, dir)
  if not dest or dest == cur then return end

  for _, win in ipairs(hs.window.orderedWindows()) do
    if win:screen() == dest and win:isStandard() then
      win:focus()
      break
    end
  end

  local f = dest:frame()
  hs.mouse.absolutePosition({ x = f.x + f.w / 2, y = f.y + f.h / 2 })
end

local function moveWindowToMonitor(dir)
  local win = hs.window.focusedWindow()
  if not win then return end

  local dest = neighbour(win:screen(), dir)
  if not dest then return end

  -- (window, noResize=false, ensureInBounds=true) keeps relative size/position
  win:moveToScreen(dest, false, true)
end

hs.hotkey.bind({ "ctrl", "cmd" }, "left",  function() focusMonitor("left") end)
hs.hotkey.bind({ "ctrl", "cmd" }, "right", function() focusMonitor("right") end)

hs.hotkey.bind({ "ctrl", "cmd", "shift" }, "left",  function() moveWindowToMonitor("left") end)
hs.hotkey.bind({ "ctrl", "cmd", "shift" }, "right", function() moveWindowToMonitor("right") end)

-- Reload config without quitting Hammerspoon.
hs.hotkey.bind({ "ctrl", "cmd", "shift" }, "r", hs.reload)
hs.alert.show("Hammerspoon loaded")
