-- `:Debug messages show` in an editor without noice: `:echomsg` reaches `:messages` only, so the view is empty and says
-- why. The first message that is recorded takes the hint away. A view the filter keeps empty has no hint.
return {
  id = "debugging.messages-empty",
  feature = "debugging.messages-view",
  title = "debugging.nvim: an empty :Debug messages show says that nothing records and points to :messages",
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
    { keys = [[:echomsg "build finished"<CR>]], note = "a message only :messages has" },
    { keys = ":Debug messages show<CR>", note = "the messages view" },
    { wait = [[_G.on_screen("(no messages)")]], note = "is empty" },
    {
      wait = [[_G.on_screen("No recorder is attached here (needs noice): see :messages")]],
      note = "and says why, in full",
    },
    { lua = [[_G.toast("info", "compile ok")]], note = "a message is recorded" },
    { wait = [[_G.shows("recent_messages", "compile ok")]], note = "the view shows it" },
    { wait = [[not _G.on_screen("No recorder is attached")]], note = "the hint is gone" },
    { keys = ":Debug noice errors<CR>", note = "the view of the errors" },
    { wait = [[_G.shows("recent_errors", "(no messages)")]], note = "is empty" },
    {
      expect = [[not _G.on_screen("No recorder is attached")]],
      note = "because of the filter: no hint",
    },
  },
  judge = {},
  manual = {},
}
