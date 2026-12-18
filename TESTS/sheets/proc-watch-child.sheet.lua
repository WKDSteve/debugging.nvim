-- The hand line of debugging.proc-watch ("once on Windows while a freeze happens: :Debug proc watch lists the child
-- process that lived longest at the top"), with a stand-in for the freeze: a child of the editor (`ping -n 12`) is
-- started while the watcher runs for 6 s. The summary table ("ZUSAMMENFASSUNG", sorted by life time, longest first)
-- lists it with its pid and the editor as its parent, and the life times descend down the whole table. The watcher
-- looks at the whole machine, so the check is on the order and on this child, not on the row that is first on a busy
-- machine. Windows only (the watcher is).
return {
  id = "debugging.proc-watch-child",
  task = "debugging.nvim/abnahme-zwischenablage-startup-benchmark-und-proc-watch-von",
  title = "debugging.nvim: :Debug proc watch lists a child of the editor in its summary, longest-lived first",
  engine = "rpc",
  sizes = { { rows = 40, cols = 140 } },
  requires = {
    { lua = [[vim.fn.has("win32") == 1]], reason = "the process watcher is Windows only" },
  },
  steps = {
    {
      lua = [[vim.opt.shortmess:append("I")
      vim.o.swapfile = false
      require("debugging").setup({})
      _G.editor_pid = vim.fn.getpid()
      _G.rows = function()
        local out, seen = {}, false
        for _, line in ipairs(vim.api.nvim_buf_get_lines(_G.out, 0, -1, false)) do
          seen = seen or line:find("ZUSAMMENFASSUNG", 1, true) ~= nil
          local life, _, name, pid, ppid = line:match("^%s*([%d,%.]+)%s+([%d,%.]+)%s+(%S+)%s+(%d+)%s+(%d+)")
          if seen and life then
            out[#out + 1] = { life = tonumber((life:gsub(",", "."))), name = name, pid = tonumber(pid), ppid = tonumber(ppid) }
          end
        end
        return out
      end]],
      note = "the real setup",
    },
    { keys = ":Debug proc watch 6<CR>", note = "watch for six seconds" },
    { wait = [[vim.bo.buftype == "terminal"]], timeout = 5000, note = "the watcher's terminal" },
    {
      wait = [[table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("laeuft", 1, true) ~= nil]],
      timeout = 15000,
      note = "it is watching",
    },
    {
      lua = [[_G.out = vim.api.nvim_get_current_buf()
      vim.cmd("wincmd p")
      _G.job = vim.fn.jobstart({ "ping", "-n", "12", "127.0.0.1" })
      _G.job_pid = vim.fn.jobpid(_G.job)]],
      note = "the stand-in for a freeze: a child of the editor that lives on",
    },
    {
      wait = [[vim.fn.jobwait({ vim.fn.getbufvar(_G.out, "&channel") }, 0)[1] ~= -1]],
      timeout = 40000,
      note = "the watcher ends and prints its summary",
    },
    { expect = [[#_G.rows() > 0]], note = "the summary table has rows" },
    {
      expect = [[(function()
        local rows = _G.rows()
        for i = 2, #rows do
          if rows[i].life > rows[i - 1].life then
            return false
          end
        end
        return true
      end)()]],
      note = "the life times descend: the longest-lived process is at the top",
    },
    {
      expect = [[(function()
        for _, r in ipairs(_G.rows()) do
          if r.pid == _G.job_pid then
            return r.ppid == _G.editor_pid and r.name:lower() == "ping.exe" and r.life > 4000
          end
        end
        return false
      end)()]],
      note = "the child of the editor is in the table with the editor as its parent and a life of more than 4 s",
    },
    { lua = [[pcall(vim.fn.jobstop, _G.job)]], note = "the stand-in ends" },
  },
}
