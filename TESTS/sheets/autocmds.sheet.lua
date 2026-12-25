-- `:Debug autocmds runtime|sources|all`. The sources are a folder of the sheet, typed as `root=`, with a blank in its
-- name: the audit reads it, the quickfix list jumps to a call site, and a second audit shows the cached scan until
-- `refresh=true`.
return {
  id = "debugging.autocmds",
  feature = "debugging.autocmds",
  title = "debugging.nvim: :Debug autocmds runtime, sources (report, quickfix jump, cache, refresh) and all",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  files = {
    ["my plugin/plugin.lua"] = {
      'vim.api.nvim_create_autocmd("BufAdd", { pattern = "*", command = "echo" })',
      "",
      'vim.api.nvim_create_autocmd("BufWritePre", {',
      '  pattern = "*.lua",',
      '  command = "echo",',
      "})",
    },
  },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      require("debugging").setup({})]],
      note = "the real setup",
    },
    {
      lua = [[vim.api.nvim_create_autocmd("BufAdd", {
        group = vim.api.nvim_create_augroup("sheet_group", {}), pattern = "*", desc = "sheet autocmd", callback = function() end,
      })]],
      note = "one autocmd is registered",
    },
    { keys = ":Debug autocmds runtime<CR>", note = "the runtime view, by default BufAdd *" },
    { expect = [[_G.noted("=== Autocommands for BufAdd * ===")]], note = "a report" },
    { expect = [[_G.noted("Group: sheet_group")]], note = "with the group" },
    { expect = [[_G.noted("Description: sheet autocmd")]], note = "and the description" },
    {
      keys = ":Debug autocmds runtime BufAd *<CR>",
      ignore_errmsg = true,
      note = "a mistyped event",
    },
    { expect = [[_G.noted('invalid event "BufAd"')]], note = "is refused" },
    {
      keys = ":Debug autocmds sources root=<C-r>=g:testing_files<CR>/my plugin<CR>",
      note = "the audit of a folder",
    },
    { expect = [[vim.bo.filetype == "autocmd-audit"]], note = "opens a report" },
    { expect = [[_G.has(_G.text(), "Total autocmds found: 2")]], note = "with both call sites" },
    { expect = [[_G.has(_G.text(), "plugin.lua:3")]], note = "and their place" },
    { keys = ":close<CR>", note = "close the report" },
    {
      lua = [[vim.fn.writefile({ 'vim.api.nvim_create_autocmd("VimResized", { command = "echo" })' }, vim.g.testing_files .. "/my plugin/new.lua")]],
      note = "a third call site is written",
    },
    {
      keys = ":Debug autocmds sources root=<C-r>=g:testing_files<CR>/my plugin<CR>",
      note = "again",
    },
    {
      expect = [[_G.has(_G.text(), "Total autocmds found: 2")]],
      note = "still the scan from the cache",
    },
    { keys = ":close<CR>", note = "close the report" },
    {
      keys = ":Debug autocmds sources refresh=true root=<C-r>=g:testing_files<CR>/my plugin<CR>",
      note = "with refresh=true",
    },
    { expect = [[_G.has(_G.text(), "Total autocmds found: 3")]], note = "the new one is found" },
    { keys = ":close<CR>", note = "close the report" },
    {
      keys = ":Debug autocmds sources event=BufWritePre qf=true root=<C-r>=g:testing_files<CR>/my plugin<CR>",
      note = "one event, as a quickfix list",
    },
    {
      expect = [[vim.fn.getqflist({ title = 0 }).title == "Autocmd sources (BufWritePre)"]],
      note = "the list has a title",
    },
    { expect = [[#vim.fn.getqflist() == 1]], note = "and one entry" },
    { keys = ":cfirst<CR>", note = "jump" },
    {
      expect = [[vim.fn.expand("%:t") == "plugin.lua" and vim.fn.line(".") == 3]],
      note = "to the line of the call",
    },
    {
      keys = ":Debug autocmds all event=BufAdd root=<C-r>=g:testing_files<CR>/my plugin<CR>",
      note = "sources and runtime together",
    },
    {
      expect = [[_G.has(_G.text(), "### BufAdd  (defined 1, registered ")]],
      note = "the event with both counts",
    },
    { expect = [[_G.has(_G.text(), "plugin.lua:1")]], note = "where it is defined" },
    { expect = [[_G.has(_G.text(), "group=sheet_group")]], note = "and which group is registered" },
  },
  judge = {},
  manual = {},
}
