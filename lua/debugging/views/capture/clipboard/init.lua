---@module 'debugging.views.capture.clipboard'
--- Clipboard helper, delegating to lib.nvim.cross.copy_to_clipboard.
---
--- This module's own per-OS fallback chain (pbcopy/clip.exe/wl-copy/xclip/
--- xsel, plus a WSL clip.exe path and a command-injection fix) was
--- upstreamed into lib.nvim.cross.copy_to_clipboard rather than kept as a
--- private duplicate. Debug notifications are coarser now (one overall
--- result instead of one per tool tried) since the shared helper doesn't
--- expose per-step hooks.

local notify = require("lib.nvim.notify").create("[debugging.views.capture.clipboard]")
local copy_to_clipboard = require("lib.nvim.cross.copy_to_clipboard")

--- Without `on_done` this waits for the clipboard tool and returns the result.
--- With `on_done` it does not wait: nil is returned and `on_done(ok)` comes later.
--- A lib.nvim without the callback form copies synchronously; `on_done` then
--- still comes, on a later tick.
---@param text string
---@param debug boolean
---@param on_done? fun(ok: boolean)
---@return boolean|nil
return function(text, debug, on_done)
  local function report(ok)
    if debug then
      notify.debug(ok and "clipboard write ok" or "clipboard write failed (no provider available)")
    end
  end

  if not on_done then
    local ok = copy_to_clipboard(text)
    report(ok)
    return ok
  end

  local function finish(ok)
    report(ok)
    on_done(ok)
  end
  -- The callback form answers nil; a boolean means an older lib.nvim ignored the callback.
  local answered = copy_to_clipboard(text, finish)
  if type(answered) == "boolean" then
    vim.schedule(function()
      finish(answered)
    end)
  end
  return nil
end
