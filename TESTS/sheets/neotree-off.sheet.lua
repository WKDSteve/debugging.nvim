-- The bridge to a Neo-tree safety layer of the user's own config is off by default: `:Debug neotree` is no category.
return {
  id = "debugging.neotree-off",
  feature = "debugging.neotree",
  title = "debugging.nvim: :Debug neotree does not exist until features.neotree is on",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({})]],
      note = "the real setup",
    },
    { input = ":Debug neotree status<CR>", note = "with the defaults" },
    { prompt = "hit-enter", note = "an answer longer than the command line" },
    { input = "<CR>", note = "read" },
    {
      wait = [[_G.noted("unknown subcommand 'neotree'")]],
      note = "the category is refused by name",
    },
    {
      expect = [[not vim.tbl_contains(vim.fn.getcompletion("Debug ", "cmdline"), "neotree")]],
      note = "and not offered",
    },
  },
  judge = {},
  manual = {},
}
