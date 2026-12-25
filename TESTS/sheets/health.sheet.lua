-- `:Debug health` opens the health report; an option that is none is named there.
return {
  id = "debugging.health",
  feature = "debugging.health",
  title = "debugging.nvim: :Debug health opens the report, an unknown option is named, no section fails",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({ no_such_option = 1 })]],
      note = "the real setup",
    },
    { keys = ":Debug health<CR>", timeout = 30000, note = "the report" },
    { expect = [[vim.bo.filetype == "checkhealth"]], note = "opens" },
    { expect = [[_G.has(_G.text(), "debugging: configuration")]], note = "with the configuration" },
    { expect = [[_G.has(_G.text(), "no_such_option")]], note = "the unknown option is named" },
    {
      expect = [[_G.has(_G.text(), "debugging: proc (freeze diagnosis)")]],
      note = "the later sections are there",
    },
    { expect = [[not _G.text():find("ERROR", 1, true)]], note = "and nothing is an error" },
  },
  judge = {},
  manual = {},
}
