---@module 'debugging.tools.proc_trace'
--- `:Debug proc {start|stop|status|log|watch}` — diagnose UI freezes.
---
--- Thin command-surface layer over `lib.nvim.system.proc_trace` (which does
--- the actual instrumentation of vim.fn.system/systemlist, vim.system, and
--- vim.fn.jobstart). This module adds the pieces that are genuinely
--- debugging.nvim's job: opening the resulting log in a buffer, and driving
--- a bundled external process-watcher script for the blind spots
--- `proc_trace` cannot see (LSP clients and other C-internal spawns never go
--- through the wrapped Lua APIs).
---
--- `start`/`stop` only make sense called early — ideally the very first line
--- of init.lua, before any plugin can cache a local reference to the
--- functions being wrapped. Starting late (e.g. after `:Debug proc start`
--- once Neovim is already up) still catches everything that spawns AFTER
--- that point, which is enough for freezes that happen on a later action
--- (opening a file, an LSP attach, ...) rather than at startup itself.

require("debugging.tools.@types")

local notify = require("lib.nvim.notify").create("[debugging.tools.proc_trace]")

local M = {}

---@internal
---@param args string[]?
---@return Dbg.Tools.ProcTraceOpts|nil
local function parse_start_args(args)
  if not args or not args[1] then
    return nil
  end
  local threshold = tonumber(args[1])
  if not threshold then
    notify.warn(("ignoring non-numeric threshold_ms: %q"):format(args[1]))
    return nil
  end
  return { threshold_ms = threshold }
end

---Start instrumentation. `:Debug proc start [threshold_ms]`.
---@param args string[]
---@return nil
function M.start(args)
  local ok, trace = pcall(require, "lib.nvim.system.proc_trace")
  if not ok then
    notify.error("lib.nvim.system.proc_trace not available: " .. tostring(trace))
    return
  end
  local opts = parse_start_args(args)
  -- The tracer raises (no log directory) or answers `active = false` (no log file): nothing is traced then.
  local started, result = pcall(trace.start, opts)
  if not started or result.active == false then
    local why = started and ("cannot write " .. tostring(result.path)) or tostring(result)
    notify.error("tracing NOT started: " .. why)
    return
  end
  notify.info(("tracing active → %s"):format(result.path))
end

---Stop instrumentation. `:Debug proc stop`.
---@return nil
function M.stop()
  local ok, trace = pcall(require, "lib.nvim.system.proc_trace")
  if not ok then
    notify.error("lib.nvim.system.proc_trace not available: " .. tostring(trace))
    return
  end
  local result = trace.stop()
  notify.info(("stopped (log: %s)"):format(tostring(result.path)))
end

---Print whether tracing is active and the current log path.
---`:Debug proc status`.
---@return nil
function M.status()
  local ok, trace = pcall(require, "lib.nvim.system.proc_trace")
  if not ok then
    notify.error("lib.nvim.system.proc_trace not available: " .. tostring(trace))
    return
  end
  notify.info(("active=%s  log=%s"):format(tostring(trace.is_active()), tostring(trace.log_path())))
end

---Open the proc_trace log in a scratch tab. `:Debug proc log`.
---@return nil
function M.open_log()
  local ok, trace = pcall(require, "lib.nvim.system.proc_trace")
  if not ok then
    notify.error("lib.nvim.system.proc_trace not available: " .. tostring(trace))
    return
  end
  local path = trace.log_path()
  local earlier = not path
  if earlier then
    -- Not started in this session. The log of an earlier one (a freeze that ended in a restart) is still at the
    -- tracer's default place, and `proc start` would write over it: open it, do not ask for a start.
    path = vim.fn.stdpath("state") .. "/proc_trace.log"
  end
  if not path or vim.fn.filereadable(path) == 0 then
    notify.warn("no proc_trace log yet — run `:Debug proc start` first")
    return
  end
  if earlier then
    notify.info("log of an earlier session (`:Debug proc start` replaces it)")
  end
  vim.cmd("tabnew")
  require("lib.nvim.buffer.open_literal")(path, { mods = { silent = true } })
  vim.bo.bufhidden = "wipe"
end

---@internal
--- Locate the bundled PowerShell process-watcher script on the runtimepath.
---@return string|nil
local function find_watch_script()
  local hits = vim.api.nvim_get_runtime_file("scripts/watch-nvim-procs.ps1", false)
  return hits[1]
end

---The PowerShell the watcher runs in: pwsh, else Windows PowerShell, by its full path. Windows looks for a bare
---program name in the current folder before $PATH, so a cloned project that holds a `pwsh.exe` would have it started.
---With a lib.nvim that cannot look a program up yet, the bare name.
---@return string|nil program  nil when there is none on $PATH
function M.powershell()
  local ok, executable = pcall(require, "lib.nvim.cross.executable")
  local can_look_up = ok and type(executable.program) == "function"
  for _, name in ipairs({ "pwsh", "powershell" }) do
    local program = name
    if can_look_up then
      program = executable.program(name)
    end
    -- also for a full path: a pwsh of the Microsoft Store is a link that `jobstart` refuses to start
    if program and vim.fn.executable(program) == 1 then
      return program
    end
  end
  return nil
end

---Open a terminal split running the bundled external process watcher.
---`:Debug proc watch [seconds]`. Windows-only: the script inspects the
---Win32 process tree via CIM, which has no equivalent this plugin bundles
---for other platforms. On Linux/macOS, `pstree`/`ps` from a regular terminal
---cover the same ground well enough that a bundled script isn't worth it.
---@param args string[]
---@return nil
function M.watch(args)
  if vim.fn.has("win32") ~= 1 then
    notify.warn(
      "`:Debug proc watch` bundles a Windows-only script (Win32 CIM process tree). "
        .. "On this platform, use `pstree -p <nvim_pid>` or `watch -n0.2 'pgrep -P <nvim_pid>'` instead."
    )
    return
  end

  local script = find_watch_script()
  if not script then
    notify.error("scripts/watch-nvim-procs.ps1 not found on the runtimepath")
    return
  end

  local seconds = 120
  if args and args[1] then
    local parsed = tonumber(args[1])
    if parsed then
      seconds = parsed
    else
      notify.warn(("ignoring non-numeric seconds: %q"):format(args[1]))
    end
  end
  local shell_exe = M.powershell()
  if not shell_exe then
    notify.error("`:Debug proc watch` needs PowerShell: neither pwsh nor powershell is on $PATH")
    return
  end

  -- A new, empty buffer: a terminal job takes over the current buffer, and `:split` alone would hand it the
  -- user's file (its text replaced by the watcher output, or an error when it has unsaved changes).
  vim.cmd("botright new")
  local cmd = {
    shell_exe,
    "-NoLogo",
    "-NoProfile",
    "-File",
    script,
    "-Seconds",
    tostring(seconds),
    -- without it the script reports the children of every Neovim on the machine
    "-RootPid",
    tostring(vim.fn.getpid()),
  }
  -- `jobstart({ term = true })` replaces the deprecated `termopen`, but only
  -- exists from 0.11, the plugin's minimum. Older versions still fall
  -- back to the deprecated call -- a deliberate gate, not an oversight.
  if vim.fn.has("nvim-0.11") == 1 then
    vim.fn.jobstart(cmd, { term = true })
  else
    ---@diagnostic disable-next-line: deprecated
    vim.fn.termopen(cmd)
  end
  vim.cmd("startinsert")
  notify.info(("watching child processes for %ds — reproduce the freeze now"):format(seconds))
end

return M
