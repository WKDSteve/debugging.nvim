-- TESTS/sheets/_helpers.lua -- what several test sheets need in their child editor. Not a sheet (`testing.sheet` only
-- reads *.sheet.lua); a sheet's first step runs it with `dofile`, the child's working directory is the project root.
-- The check words (`noted`, `forget`, `text`, ...) are those of `testing.sheet.words`.

vim.opt.shortmess:append("I")
vim.o.swapfile = false

---Put ui.nvim on the runtimepath (TESTS/minimal_init.lua found it and left it off).
function _G.use_ui()
  vim.opt.rtp:append(vim.g.debugging_sheets_ui_nvim)
end

---The window a debug view is shown in, found by the tag the plugin gives it.
---@param tag "recent_messages"|"recent_all"|"recent_errors"
---@return integer|nil
function _G.view(tag)
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.w[win].custom_tag == tag then
      return win
    end
  end
end

---Whether that view shows `part` (plain).
---@param tag string
---@param part string
---@return boolean
function _G.shows(tag, part)
  local win = _G.view(tag)
  return win ~= nil and _G.text(vim.api.nvim_win_get_buf(win)):find(part, 1, true) ~= nil
end

---A message of another plugin as a toast of lib.nvim.notify, which is what the store behind the views records without a
---message renderer (noice).
---@param level "info"|"warn"|"error"
---@param message string
function _G.toast(level, message)
  require("lib.nvim.notify").create("[build]", { popup = true })[level](message)
end

---The clipboard of a machine without a provider: the `+` register keeps nothing, so an OS tool is started, and every one
---of them is a recording stand-in (the sheet's `fakes`). `calls()` lists their starts.
function _G.stand_in_clipboard()
  local programs = { "powershell", "pbcopy", "wl-copy", "xclip", "xsel", "clip.exe" }
  if vim.fn.has("win32") == 1 then
    local path = vim.fn.getcwd() .. "/TESTS/sheets/fixtures/windows_stand_in_argv.lua"
    assert(load(table.concat(vim.fn.readfile(path), "\n"), "=windows stand-in argv"))(programs)
  end
  local function keep_nothing() end
  local function empty()
    return {}
  end
  vim.g.clipboard = {
    name = "sheet-none",
    copy = { ["+"] = keep_nothing, ["*"] = keep_nothing },
    paste = { ["+"] = empty, ["*"] = empty },
  }
  function _G.calls()
    local out = {}
    for _, program in ipairs(programs) do
      vim.list_extend(out, require("testing.fake_programs").read(vim.env.TESTING_FAKES, program))
    end
    return out
  end
end

---The log files the capture has written.
---@return string[]
function _G.captures()
  return vim.fn.glob(vim.fn.stdpath("state") .. "/debug_views/messages-*.log", true, true)
end
