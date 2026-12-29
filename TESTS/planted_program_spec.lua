-- TESTS/planted_program_spec.lua -- `:Debug proc watch` never starts a PowerShell of the current folder: Windows looks
-- for a bare program name there before $PATH, and a cloned project can bring its own `pwsh.exe`. Elsewhere Windows is
-- simulated (the system name, a $PATH entry with backslashes). Nothing is started: jobstart and termopen are stand-ins.

return function(H)
  local LIB, IS_WINDOWS = "lib.nvim.cross.executable", "lib.nvim.cross.platform.is_windows"
  local uv = vim.uv
  local real_windows = vim.fn.has("win32") == 1
  local saved = {
    lib = package.loaded[LIB],
    is_windows = package.loaded[IS_WINDOWS],
    uname = uv.os_uname,
    has = vim.fn.has,
    jobstart = vim.fn.jobstart,
    termopen = vim.fn.termopen,
    notify = vim.notify,
    path = vim.env.PATH,
    pathext = vim.env.PATHEXT,
    cwd = vim.fn.getcwd(),
  }

  local root = vim.fn.tempname()
  vim.fn.mkdir(root .. "/project", "p")
  root = vim.fs.normalize(assert(uv.fs_realpath(root)))
  local project, bin = root .. "/project", root .. "/of path"
  if real_windows then
    vim.fn.mkdir(bin, "p")
  end
  -- The lookup joins folder and name with a backslash, which is part of a file name elsewhere.
  -- Two slashes in front are an absolute folder to it, and the same as one to Linux and macOS.
  local entry = real_windows and bin:gsub("/", "\\") or ("/" .. bin)

  ---@param file string
  local function program_file(file)
    vim.fn.writefile({}, file)
    assert(uv.fs_chmod(file, 493)) -- 0755
  end
  ---@param name string
  ---@return string path  as the lookup names it
  local function install(name)
    program_file(real_windows and (bin .. "/" .. name) or (bin .. "\\" .. name))
    return entry .. "\\" .. name
  end

  local ran, problem = xpcall(function()
    ---@type string[][]
    local starts = {}
    local messages = {}
    vim.fn.jobstart = function(argv)
      starts[#starts + 1] = argv
      return 1
    end
    vim.fn.termopen = vim.fn.jobstart
    vim.notify = function(msg)
      messages[#messages + 1] = tostring(msg)
    end
    if not real_windows then
      uv.os_uname = function()
        return { sysname = "Windows_NT", release = "10.0", version = "", machine = "x86_64" }
      end
      package.loaded[IS_WINDOWS] = function()
        return true
      end
      vim.fn.has = function(feature)
        return feature == "win32" and 1 or saved.has(feature)
      end
    end
    package.loaded[LIB] = nil
    local lib = require(LIB)
    H.ok(type(lib.program) == "function", "this lib.nvim resolves a program")
    local proc_trace = require("debugging.tools.proc_trace")

    ---@return string|nil program  what `:Debug proc watch 5` starts
    ---@return string text         what it says
    ---@return integer opened      windows it opened
    local function watch()
      starts, messages = {}, {}
      lib.clear()
      local before = #vim.api.nvim_list_wins()
      proc_trace.watch({ "5" })
      local opened = #vim.api.nvim_list_wins() - before
      vim.cmd("stopinsert")
      if opened > 0 then
        vim.cmd("bwipeout!")
      end
      return starts[1] and starts[1][1], table.concat(messages, "\n"), opened
    end

    ---@return string  the line of `:checkhealth` about PowerShell
    local function health_line()
      local real, line = {}, nil
      for _, kind in ipairs({ "start", "ok", "warn", "info", "error" }) do
        real[kind] = vim.health[kind]
        vim.health[kind] = function(msg)
          local lower = tostring(msg):lower()
          if lower:find("powershell", 1, true) then
            line = kind .. ": " .. msg
          end
        end
      end
      local ok, err = pcall(function()
        require("debugging.health").check()
      end)
      for kind, fn in pairs(real) do
        vim.health[kind] = fn
      end
      H.ok(ok, "checkhealth runs: " .. tostring(err))
      return line or ""
    end

    -- what a cloned project brings along; the relative $PATH entry is the current folder once more
    for _, name in ipairs({ "pwsh.exe", "pwsh.bat", "pwsh", "powershell.exe", "powershell" }) do
      program_file(project .. "/" .. name)
    end
    vim.env.PATHEXT = ".COM;.EXE;.BAT;.CMD"
    -- (between colons for the `executable()` of Linux and macOS, which finds the planted ones there as Windows does)
    vim.env.PATH = (real_windows and ".;" or ".;:" .. project .. ":;") .. entry
    vim.api.nvim_set_current_dir(project)

    -- none on $PATH
    local program, text, opened = watch()
    H.eq(program, nil, "none on $PATH: nothing is started")
    H.eq(opened, 0, "none on $PATH: no window is opened")
    H.match(text, "neither pwsh nor powershell", "none on $PATH: the message names them")
    H.match(health_line(), "^warn: ", "none on $PATH: checkhealth says so")

    -- Windows PowerShell only: a planted pwsh does not decide which one is taken
    local powershell = install("powershell.exe")
    program, text, opened = watch()
    H.eq(program, powershell, "the powershell of $PATH, by its full path")
    H.match(text, "watching child processes", "and says so")
    H.eq(opened, 1, "in a split")
    H.eq(starts[1][#starts[1]], tostring(vim.fn.getpid()), "the arguments stay")
    H.match(health_line(), "^ok: ", "checkhealth finds it")

    local pwsh = install("pwsh.exe")
    H.eq((watch()), pwsh, "pwsh comes first")

    -- one that cannot be started (the Store's link) does not stand in the way of the other
    local executable = vim.fn.executable
    vim.fn.executable = function(name)
      return name == pwsh and 0 or executable(name)
    end
    program = watch()
    vim.fn.executable = executable
    H.eq(program, powershell, "a pwsh jobstart would refuse is passed over")

    -- a lib.nvim from before the lookup: as before
    package.loaded[LIB] = setmetatable({}, {
      __index = function(_, key)
        if key ~= "program" then
          return lib[key]
        end
      end,
    })
    vim.fn.executable = function(name)
      return name == "powershell" and 1 or 0
    end
    program = watch()
    vim.fn.executable = executable
    H.eq(program, "powershell", "the bare name with an older lib.nvim")
  end, debug.traceback)

  uv.os_uname, vim.fn.has, vim.notify = saved.uname, saved.has, saved.notify
  vim.fn.jobstart, vim.fn.termopen = saved.jobstart, saved.termopen
  package.loaded[LIB], package.loaded[IS_WINDOWS] = saved.lib, saved.is_windows
  vim.api.nvim_set_current_dir(saved.cwd)
  vim.env.PATH, vim.env.PATHEXT = saved.path, saved.pathext
  vim.fn.delete(root, "rf")
  if not ran then
    error(problem, 0)
  end
end
