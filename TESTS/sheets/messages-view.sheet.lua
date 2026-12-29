-- `:Debug messages show`, `:Debug noice all` and `:Debug noice errors` open the recent-messages popup with a filter, live:
-- a message that arrives while it is open is appended when the filter takes it. `:Debug messages clear` and `<x` close all.
-- `gf` on a file name in the popup, which is pinned to its buffer, opens the file in the window it came from.
-- The popup is ui.nvim's (`ui.kit.message_log`); TESTS/minimal_init.lua looks it up, only this sheet puts it to use.
return {
  id = "debugging.messages-view",
  feature = "debugging.messages-view",
  title = "debugging.nvim: :Debug messages show follows new messages, :Debug noice all/errors filter, clear closes every view, gf opens a named file",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  requires = {
    {
      lua = "vim.g.debugging_sheets_ui_nvim ~= nil",
      reason = "ui.nvim not found by TESTS/minimal_init.lua",
    },
  },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      _G.use_ui()
      require("debugging").setup({})]],
      note = "the real setup",
    },
    {
      lua = [[_G.toast("info", "compile ok") _G.toast("warn", "unused variable") _G.toast("error", "link failed")]],
      note = "a build says something at three levels",
    },
    { keys = ":Debug messages show<CR>", note = "the messages view" },
    { wait = [[_G.shows("recent_messages", "compile ok")]], note = "it shows the message" },
    { expect = [[_G.shows("recent_messages", "unused variable")]], note = "and the warning" },
    { expect = [[not _G.shows("recent_messages", "link failed")]], note = "but no error" },
    {
      lua = [[_G.toast("error", "late error") _G.toast("info", "second run ok")]],
      note = "the build runs again",
    },
    {
      wait = [[_G.shows("recent_messages", "second run ok")]],
      note = "the open view has the new message by itself",
    },
    {
      expect = [[not _G.shows("recent_messages", "late error")]],
      note = "the new error is filtered too",
    },
    { keys = ":Debug messages clear<CR>", note = "close it" },
    { expect = [[_G.view("recent_messages") == nil]], note = "the view is gone" },
    { keys = ":Debug noice all<CR>", note = "the view of everything" },
    { wait = [[_G.shows("recent_all", "compile ok")]], note = "it shows the message" },
    { expect = [[_G.shows("recent_all", "link failed")]], note = "and the error" },
    { keys = ":Debug noice errors<CR>", note = "the view of the errors" },
    { wait = [[_G.shows("recent_errors", "link failed")]], note = "it shows the error" },
    { expect = [[not _G.shows("recent_errors", "compile ok")]], note = "but no message" },
    { expect = [[not _G.shows("recent_errors", "unused variable")]], note = "and no warning" },
    { keys = ":Debug messages show<CR>", note = "a third view" },
    { wait = [[_G.view("recent_messages") ~= nil]], note = "three views are open" },
    { keys = ":Debug messages clear<CR>", note = "close all of them" },
    {
      expect = [[not (_G.view("recent_messages") or _G.view("recent_all") or _G.view("recent_errors"))]],
      note = "none is left",
    },
    { keys = "<e", note = "the errors by key" },
    { wait = [[_G.view("recent_errors") ~= nil]], note = "the view is open" },
    { keys = "<x", note = "close by key" },
    { expect = [[_G.view("recent_errors") == nil]], note = "the view is gone" },
    { expect = [[_G.noted("All debug windows closed")]], note = "the key says so" },
    { lua = [[_G.toast("error", "README.md:3: boom")]], note = "an error names a file" },
    { keys = "<e", note = "the errors again" },
    { wait = [[_G.shows("recent_errors", "README.md:3")]], note = "it is listed" },
    { lua = [[vim.fn.search("README", "w")]], note = "the cursor on the file name" },
    { keys = "gf", note = "open the file" },
    {
      wait = [[vim.fn.expand("%:t") == "README.md" and vim.fn.line(".") == 3]],
      note = "it opens at its line",
    },
    { expect = [[vim.api.nvim_win_get_config(0).relative == ""]], note = "in an ordinary window" },
  },
  judge = {},
  manual = {},
}
