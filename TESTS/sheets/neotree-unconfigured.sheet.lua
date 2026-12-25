-- With `features.neotree` on but no such layer in the config every action is one warning, no error.
return {
  id = "debugging.neotree-unconfigured",
  feature = "debugging.neotree",
  title = "debugging.nvim: :Debug neotree without a configured target only warns",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({ features = { neotree = true } })]],
      note = "the real setup",
    },
    { keys = ":Debug neotree status<CR>", note = "the watcher quarantine" },
    {
      expect = [[_G.noted("'config.neotree.watcher_quarantine' not found")]],
      note = "a warning names the missing module",
    },
    { keys = ":Debug neotree queue-clear<CR>", note = "the safety layer" },
    { expect = [[_G.noted("'config.neotree.safety' not found")]], note = "a warning as well" },
    { expect = [[not _G.noted("unexpected error")]], note = "nothing raised" },
  },
  judge = {},
  manual = {},
}
