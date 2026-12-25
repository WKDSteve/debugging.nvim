-- `:Debug indent show` reports the indent options of the buffer, `:Debug indent treesitter [true|false]` turns
-- `cindent`/`smartindent` off (so that an `indentexpr` decides) or on again.
return {
  id = "debugging.indent",
  feature = "debugging.indent",
  title = "debugging.nvim: :Debug indent show reports the options, :Debug indent treesitter switches cindent and smartindent",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({})]],
      note = "the real setup",
    },
    {
      keys = ":setlocal shiftwidth=3 cindent smartindent<CR>",
      note = "a buffer with its own indent options",
    },
    { keys = ":Debug indent show<CR>", note = "report them" },
    { expect = [[_G.noted("shiftwidth = 3")]], note = "the width" },
    { expect = [[_G.noted("cindent = true")]], note = "and the provider" },
    { keys = ":Debug indent treesitter<CR>", note = "leave it to the indentexpr" },
    { expect = "not vim.bo.cindent and not vim.bo.smartindent", note = "both are off" },
    { keys = ":Debug indent treesitter false<CR>", note = "and back" },
    { expect = "vim.bo.cindent and vim.bo.smartindent", note = "both are on" },
    {
      keys = ":Debug indent treesitter maybe<CR>",
      ignore_errmsg = true,
      note = "a value that is none",
    },
    { expect = [[_G.noted("expected true or false")]], note = "is refused" },
    { expect = "vim.bo.cindent and vim.bo.smartindent", note = "and changes nothing" },
  },
  judge = {},
  manual = {},
}
