-- `:Debug markdown inline` writes what it finds about the highlighting of the buffer to a log file,
-- `:Debug markdown log` opens it.
return {
  id = "debugging.markdown-log",
  feature = "debugging.markdown-log",
  title = "debugging.nvim: :Debug markdown inline writes a log about the buffer, :Debug markdown log opens it",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  files = { ["note.md"] = "a `code` word" },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({})]],
      note = "the real setup",
    },
    { keys = ":Debug markdown log<CR>", note = "before there is one" },
    { expect = [[_G.noted("no log file found")]], note = "the user is told" },
    {
      lua = [[vim.cmd("edit " .. vim.fn.fnameescape(vim.g.testing_files .. "/note.md"))]],
      note = "a Markdown file",
    },
    { keys = ":Debug markdown inline<CR>", note = "gather" },
    { expect = [[_G.noted("wrote debug log to")]], note = "the user is told where" },
    {
      expect = [[#vim.fn.glob(vim.fn.stdpath("data") .. "/debuglog/markdown_inline/debuglog_*.log", true, true) == 1]],
      note = "the file is there",
    },
    { keys = ":Debug markdown log<CR>", note = "open it" },
    {
      expect = "#vim.api.nvim_list_tabpages() == 2 and vim.bo.readonly",
      note = "in a tab, read-only",
    },
    { expect = [[_G.has(_G.text(), "Markdown Inline Highlight Debug")]], note = "it is that log" },
    { expect = [[_G.has(_G.text(), "a `code` word")]], note = "about that buffer" },
  },
  judge = {},
  manual = {},
}
