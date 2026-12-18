-- The hand line of debugging.performance-startup ("once with the real config: :Debug performance startup 5 lists the
-- slowest plugins of the config at the top") on the installed config (`config = "user"`: the measured headless
-- Neovim inherits the child's environment, so it starts with that config too). A skip on CI and where there is no
-- installed config. Checked: plausible times (a positive average, the minimum not above the maximum), the report
-- lists scripts of the config's own start (the config's init and its plugin manager), and the list runs from the
-- slowest down. What the slowest script is stays with whoever reads the report.
return {
  id = "debugging.performance-startup-real-config",
  task = "debugging.nvim/abnahme-zwischenablage-startup-benchmark-und-proc-watch-von",
  title = "debugging.nvim: :Debug performance startup 3 on the installed config lists its slowest scripts, slowest first",
  engine = "rpc",
  config = "user",
  sizes = { { rows = 40, cols = 120 } },
  steps = {
    { wait = "package.loaded['lazy'] ~= nil", timeout = 60000, note = "the config started" },
    { wait = "vim.fn.exists(':Debug') == 2", timeout = 30000, note = "the Debug command is there" },
    { keys = ":Debug performance startup 3<CR>", note = "three runs of the config's own start" },
    {
      wait = [[vim.bo.filetype == "startup-benchmark"]],
      timeout = 120000,
      note = "the report split",
    },
    {
      expect = [[vim.api.nvim_buf_get_lines(0, 3, 4, false)[1] == "Runs: 3"]],
      note = "all three runs are counted",
    },
    {
      expect = [[(function()
        local line = vim.api.nvim_buf_get_lines(0, 4, 5, false)[1]
        local avg, min, max = line:match("avg ([%d%.]+) ms %(min ([%d%.]+), max ([%d%.]+)%)")
        return tonumber(avg) > 0 and tonumber(min) <= tonumber(max)
      end)()]],
      note = "plausible times",
    },
    {
      expect = [[(function()
        local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
        local prev, n = math.huge, 0
        for _, l in ipairs(lines) do
          local ms = l:match("^%s+([%d%.]+) ms  ")
          if ms then
            n = n + 1
            if tonumber(ms) > prev then
              return false
            end
            prev = tonumber(ms)
          end
        end
        return n >= 5
      end)()]],
      note = "at least five scripts listed, the slowest first",
    },
    {
      expect = [[table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):lower():find("lazy", 1, true) ~= nil]],
      note = "the plugin manager of the config is among them",
    },
  },
}
