-- TESTS/sheets/features.lua -- the functionalities of debugging.nvim a test sheet runs, read by testing.nvim
-- (`testing perf`, `testing sheets report`). A feature sheet names its entry with `feature = "<id>"`; an entry without a
-- sheet says why with `perf`.
--
-- Every category that starts a process is here. `cursor`, `dump`, `filetree` and `neotest` read the editor's own state,
-- start no process and are checked by the specs; they are no entries.
return {
  {
    id = "debugging.performance-startup",
    title = ":Debug performance startup [runs] starts a headless Neovim under --startuptime per run and shows the total and the slowest scripts",
    surface = { "command:Debug performance startup" },
    docs = "README.md",
  },
  {
    id = "debugging.proc-trace",
    title = ":Debug proc start|stop|log logs the duration of every system()/jobstart()/vim.system() call and opens the log",
    surface = {
      "command:Debug proc start",
      "command:Debug proc stop",
      "command:Debug proc log",
    },
    docs = "README.md",
  },
  {
    id = "debugging.proc-watch",
    title = ":Debug proc watch [seconds] runs the bundled PowerShell process watcher in a terminal split (Windows; elsewhere a hint)",
    surface = { "command:Debug proc watch" },
    docs = "README.md",
  },
  {
    id = "debugging.messages-capture",
    title = "<lt>c / :Debug messages capture writes :messages to a log file and to the system clipboard (an OS tool when the + register has no provider)",
    surface = {
      "command:Debug messages capture",
      "config:views.keymaps.capture",
    },
    docs = "README.md",
  },
  {
    id = "debugging.messages-view",
    title = ":Debug messages show, :Debug noice all|errors open the recent messages with a filter and follow new ones, :Debug messages clear closes every view",
    surface = {
      "command:Debug messages show",
      "command:Debug messages clear",
      "command:Debug noice all",
      "command:Debug noice errors",
      "binding:<lt>e",
      "binding:<lt>x",
    },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.capture-sinks",
    title = ":Debug messages capture writes :messages to file and clipboard, <lt>f to the file only, <lt>y to the clipboard only",
    surface = { "binding:<lt>f", "binding:<lt>y" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.proc-traceback",
    title = ":Debug proc start [threshold_ms] logs a call over the threshold with its traceback, :Debug proc status says what is active",
    surface = { "command:Debug proc status" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.autocmds",
    title = ":Debug autocmds runtime|sources|all: the registered autocmds, their definitions (report or quickfix list, cached), both together",
    surface = {
      "command:Debug autocmds runtime",
      "command:Debug autocmds sources",
      "command:Debug autocmds all",
    },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.reports",
    title = ":Debug report buf|tab|win and :Debug inspect buffer|window|tab report the current handle or a given one",
    surface = {
      "command:Debug report buf",
      "command:Debug report tab",
      "command:Debug report win",
      "command:Debug inspect buffer",
      "command:Debug inspect window",
      "command:Debug inspect tab",
    },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.module-reload",
    title = ":Debug module reload loads the Lua module of the current buffer again",
    surface = { "command:Debug module reload" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.indent",
    title = ":Debug indent show|treesitter reports the indent options and switches cindent/smartindent",
    surface = { "command:Debug indent show", "command:Debug indent treesitter" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.keylogger",
    title = ":Debug keylogger start [file]|stop records the keys pressed in a terminal buffer",
    surface = { "command:Debug keylogger start", "command:Debug keylogger stop" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.markdown-log",
    title = ":Debug markdown inline|log writes and opens a log about the inline highlighting of the buffer",
    surface = { "command:Debug markdown inline", "command:Debug markdown log" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.neotree",
    title = ":Debug neotree is off by default and only warns when the config has no such layer",
    surface = { "config:features.neotree" },
    docs = "docs/commands.md",
  },
  {
    id = "debugging.health",
    title = ":Debug health opens the health report",
    surface = { "command:Debug health" },
    docs = "docs/commands.md",
  },
}
