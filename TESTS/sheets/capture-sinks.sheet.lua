-- `:Debug messages capture` writes `:messages` to a log file and to the clipboard, `<f` only to the file, `<y` only to the
-- clipboard. The clipboard tools are recording stand-ins: the real clipboard of the machine is never touched.
return {
  id = "debugging.capture-sinks",
  feature = "debugging.capture-sinks",
  title = "debugging.nvim: :Debug messages capture writes file and clipboard, <f the file only, <y the clipboard only",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  fakes = { "powershell", "pbcopy", "wl-copy", "xclip", "xsel", "clip.exe" },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      _G.stand_in_clipboard()
      require("debugging").setup({})]],
      note = "the real setup",
    },
    { keys = [[:echomsg "build finished: 3 warnings"<CR>]], note = "a message to capture" },
    { keys = "<f", note = "file only" },
    { wait = "#_G.captures() == 1", note = "one log file" },
    {
      expect = [[table.concat(vim.fn.readfile(_G.captures()[1]), "\n"):find("build finished: 3 warnings", 1, true) ~= nil]],
      note = "with the message in it",
    },
    { expect = [[_G.noted("→ messages-")]], note = "the user is told where the lines went" },
    { expect = "#_G.calls() == 0", note = "no clipboard tool was started" },
    { lua = "vim.fn.delete(_G.captures()[1])", note = "the file is put away" },
    { keys = "<y", note = "clipboard only" },
    { wait = "#_G.calls() == 1", timeout = 5000, note = "one clipboard tool was started" },
    { wait = [[_G.noted("lines → clipboard")]], note = "the user is told" },
    { expect = "#_G.captures() == 0", note = "no log file was written" },
    { keys = ":Debug messages capture<CR>", note = "both, by command" },
    { wait = "#_G.calls() == 2", timeout = 5000, note = "a clipboard tool was started again" },
    { wait = "#_G.captures() == 1", note = "and a log file is there" },
  },
  judge = {},
  manual = {},
}
