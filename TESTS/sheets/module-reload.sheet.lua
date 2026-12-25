-- `:Debug module reload` loads the Lua module of the current buffer again, from the disk.
return {
  id = "debugging.module-reload",
  feature = "debugging.module-reload",
  title = "debugging.nvim: :Debug module reload loads the module of the buffer again, a broken one is reported",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  files = { ["lua/sheet_mod.lua"] = "return { value = 1 }" },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({})]],
      note = "the real setup",
    },
    {
      lua = [[vim.opt.rtp:append(vim.g.testing_files)
      assert(require("sheet_mod").value == 1)
      vim.cmd("edit " .. vim.fn.fnameescape(vim.g.testing_files .. "/lua/sheet_mod.lua"))]],
      note = "a loaded module, its file is the current buffer",
    },
    { keys = ":%s/1/2/<CR>", note = "change it" },
    { keys = ":silent write<CR>", note = "save" },
    { expect = [[require("sheet_mod").value == 1]], note = "the loaded module is the old one" },
    { keys = ":Debug module reload<CR>", note = "reload" },
    { expect = [[require("sheet_mod").value == 2]], note = "the new one is loaded" },
    { expect = [[_G.noted("✓ Reloaded: sheet_mod")]], note = "the user is told" },
    { keys = ":%s/}//<CR>", note = "break it" },
    { keys = ":silent write<CR>", note = "save" },
    { keys = ":Debug module reload<CR>", ignore_errmsg = true, note = "reload" },
    { expect = [[_G.noted("✗ Error reloading sheet_mod")]], note = "the error is reported" },
    { keys = ":enew<CR>", note = "a buffer that is no Lua file" },
    { keys = ":Debug module reload<CR>", note = "reload" },
    { expect = [[_G.noted("Current buffer is not a Lua file")]], note = "is refused" },
  },
  judge = {},
  manual = {},
}
