-- TESTS/capture_async_spec.lua
-- The interactive capture paths copy to the clipboard without waiting for the
-- tool: the callback form of `copy_to_clipboard` is called, and the message
-- comes only after the copy answered. The clipboard itself is a stand-in; the
-- real one is neither read nor written.

return function(H)
  local LIB = "lib.nvim.cross.copy_to_clipboard"
  local CLIP = "debugging.views.capture.clipboard"
  local names = { LIB, CLIP, "debugging.views.capture", "debugging.views" }
  local saved = {}
  for _, name in ipairs(names) do
    saved[name] = package.loaded[name]
    package.loaded[name] = nil
  end
  local orig_notify = vim.notify
  local orig_noice = package.loaded["noice"]
  local orig_manager = package.loaded["noice.message.manager"]

  local events, pending = {}, nil
  local old_lib = false
  package.loaded[LIB] = function(_, on_done)
    if old_lib then
      events[#events + 1] = "copy:blocking"
      return true
    end
    events[#events + 1] = on_done and "copy:callback" or "copy:blocking"
    pending = on_done
    if not on_done then
      return true
    end
  end

  local ok, err = pcall(function()
    vim.notify = function(msg)
      if tostring(msg):find("clipboard", 1, true) then
        events[#events + 1] = "notify"
      end
    end
    vim.cmd("echomsg 'debugging_capture_async_marker'")

    local capture = require("debugging.views.capture")

    local answers = {}
    local returned = capture.capture_messages({ save_file = false }, function(success, _, detail)
      answers[#answers + 1] = { success = success, detail = detail }
    end)
    H.eq(returned, nil, "capture: the callback form returns nothing")
    H.eq(
      table.concat(events, " "),
      "copy:callback",
      "capture: the copy is asked for with a callback"
    )
    H.eq(#answers, 0, "capture: no answer before the copy finished")
    if pending then
      pending(true)
    end
    H.eq(#answers, 1, "capture: one answer once the copy finished")
    H.ok(answers[1] and answers[1].success, "capture: a finished copy is a success")
    H.match(
      answers[1] and answers[1].detail or "",
      "clipboard",
      "capture: the detail names the sink"
    )

    events, pending = {}, nil
    require("debugging.views").messages_capture()
    H.eq(
      table.concat(events, " "),
      "copy:callback",
      "messages_capture: nothing is reported before the copy"
    )
    if pending then
      pending(false)
    end
    H.eq(
      table.concat(events, " "),
      "copy:callback notify",
      "messages_capture: reports after the copy"
    )

    -- A lib.nvim without the callback form: it copies at once and returns a boolean.
    events, old_lib = {}, true
    answers = {}
    capture.capture_messages({ save_file = false }, function(success)
      answers[#answers + 1] = { success = success }
    end)
    H.ok(
      vim.wait(1000, function()
        return #answers == 1
      end),
      "capture: an older lib.nvim still answers"
    )
    H.ok(answers[1] and answers[1].success, "capture: and with the result of its copy")
  end)

  vim.notify = orig_notify
  package.loaded["noice"] = orig_noice
  package.loaded["noice.message.manager"] = orig_manager
  for _, name in ipairs(names) do
    package.loaded[name] = saved[name]
  end
  if not ok then
    error(err, 0)
  end
end
