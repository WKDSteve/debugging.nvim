-- `:Debug proc start 1` logs every start over 1 ms with a stack traceback and a SLOW warning. A function taken out of
-- `vim.fn` before the start is not wrapped, so its calls stay out of the log (docs of lib.nvim.system.proc_trace).
return {
  id = "debugging.proc-traceback",
  feature = "debugging.proc-traceback",
  title = "debugging.nvim: :Debug proc start logs a slow start with its traceback, status says what is active",
  engine = "rpc",
  sizes = { { rows = 30, cols = 120 } },
  files = {
    ["slow_build.lua"] = {
      "return function()",
      '  local out = vim.fn.system({ vim.v.progpath, "--version" })',
      "  return out",
      "end",
    },
  },
  setup = { module = "testing.sheet.words" },
  steps = {
    {
      lua = [[dofile(vim.fn.getcwd() .. "/TESTS/sheets/_helpers.lua")
      vim.o.cmdheight = 3 -- the SLOW warning names the whole path of nvim and may wrap past 120 columns
      require("debugging").setup({})]],
      note = "the real setup",
    },
    { keys = ":Debug proc status<CR>", note = "before any trace" },
    { expect = [[_G.noted("active=false  log=nil")]], note = "nothing is traced, there is no log" },
    {
      lua = [[_G.kept_system = vim.fn.system
      _G.slow_build = dofile(vim.g.testing_files .. "/slow_build.lua")
      function _G.kept_build() return _G.kept_system({ vim.v.progpath, "--help" }) end
      function _G.log()
        return table.concat(vim.fn.readfile(require("lib.nvim.system.proc_trace").log_path()), "\n")
      end]],
      note = "two callers: one looks vim.fn.system up, one kept it from before",
    },
    { keys = ":Debug proc start 1<CR>", note = "trace, everything over 1 ms is slow" },
    { keys = ":Debug proc status<CR>", note = "while tracing" },
    { expect = [[_G.noted("active=true  log=")]], note = "it says so" },
    {
      keys = ":call v:lua.slow_build()<CR>",
      timeout = 30000,
      note = "a start through vim.fn.system",
    },
    { expect = [[_G.has(_G.log(), "--version")]], note = "is in the log" },
    { expect = [[_G.has(_G.log(), "stack traceback:")]], note = "with a traceback" },
    { expect = [[_G.has(_G.log(), "slow_build.lua:2:")]], note = "that names the caller" },
    { wait = [[_G.noted("SLOW fn.system")]], note = "and the user is warned" },
    {
      keys = ":call v:lua.kept_build()<CR>",
      timeout = 30000,
      note = "a start through the kept function",
    },
    { expect = [[not _G.log():find("--help", 1, true)]], note = "is not in the log" },
    { keys = ":Debug proc stop<CR>", note = "stop" },
    { keys = ":Debug proc status<CR>", note = "after the trace" },
    {
      expect = [[_G.noted("active=false  log=" .. require("lib.nvim.system.proc_trace").log_path())]],
      note = "off, the log stays named",
    },
  },
  judge = {},
  manual = {},
}
