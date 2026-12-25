-- `:Debug keylogger start [file]` in a terminal buffer. The terminal is one without a process (`nvim_open_term`) that keeps
-- what is sent to it: the keys pressed are the sheet's own, inside the child editor.
return {
  id = "debugging.keylogger",
  feature = "debugging.keylogger",
  title = "debugging.nvim: :Debug keylogger records the keys of a terminal, in a file only for the session that named it",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  files = { ["logs/"] = true },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({})]],
      note = "the real setup",
    },
    {
      lua = [[vim.o.cmdheight = 4
      _G.received = ""
      vim.api.nvim_open_term(0, { on_input = function(_, _, _, data) _G.received = _G.received .. data end })
      vim.g.log = vim.g.testing_files .. "/logs/keys.log"
      function _G.log() return table.concat(vim.fn.readfile(vim.g.log), "\n") end]],
      note = "a terminal buffer",
    },
    { input = ":Debug keylogger start<CR>", note = "without a file" },
    {
      wait = [[_G.noted("Started logging keys in this terminal buffer.")]],
      note = "it names no file",
    },
    { input = "iab", note = "type into the terminal" },
    { wait = [[_G.noted("Key pressed: b")]], note = "the keys are reported" },
    { expect = [[_G.received == "ab"]], note = "and still reach the terminal" },
    { input = [[<C-\><C-n>]], note = "leave the terminal mode" },
    { wait = [[vim.api.nvim_get_mode().mode == "nt"]] },
    { input = ":Debug keylogger stop<CR>", note = "stop" },
    { wait = [[_G.noted("Stopped logging keys.")]], note = "the user is told" },
    { expect = [[vim.fn.filereadable(vim.g.log) == 0]], note = "no file was written" },
    { input = ":Debug keylogger start <C-r>=g:log<CR><CR>", note = "with a file" },
    { wait = [[_G.noted("(→ " .. vim.g.log .. ")")]], note = "it is named" },
    { input = "icd", note = "type" },
    { wait = [[_G.log():find('"d"', 1, true) ~= nil]], note = "the keys are in the file" },
    {
      expect = [[_G.has(_G.log(), "=== keylogger session ")]],
      note = "under the head of the session",
    },
    {
      expect = [[vim.fn.has("win32") == 1 or vim.fn.getfperm(vim.g.log) == "rw-------"]],
      note = "only the user may read it",
    },
    { input = [[<C-\><C-n>]], note = "leave the terminal mode" },
    { wait = [[vim.api.nvim_get_mode().mode == "nt"]] },
    { input = ":Debug keylogger stop<CR>", note = "stop" },
    { lua = "_G.before = _G.log() _G.forget()" },
    { input = ":Debug keylogger start<CR>", note = "again without a file" },
    { input = "ief", note = "type" },
    { wait = [[_G.noted("Key pressed: f")]], note = "the keys are reported" },
    { expect = "_G.log() == _G.before", note = "the file of the last session gets none of them" },
    { input = [[<C-\><C-n>]], note = "leave the terminal mode" },
    { wait = [[vim.api.nvim_get_mode().mode == "nt"]] },
    { input = ":new<CR>", note = "go to another buffer" },
    { input = "l", note = "a key there" },
    { wait = [[_G.noted("Stopped: left the terminal buffer")]], note = "ends the logging" },
  },
  judge = {},
  manual = {},
}
