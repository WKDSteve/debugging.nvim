-- TESTS/startup_spec.lua
-- Covers the pure --startuptime log parser behind `:Debug performance startup`
-- (debugging.tools.startup.parse).

return function(H)
  local startup = require("debugging.tools.startup")

  -- A representative --startuptime log: a header, the "NVIM STARTED" total
  -- line, and three "sourcing" lines with a self-time third column.
  local log = {
    "times in msec",
    " clock   self+sourced   self:  sourced script",
    "000.006  000.006: --- NVIM STARTING ---",
    "010.100  002.500  002.500: sourcing /cfg/slow.lua",
    "012.200  000.400  000.400: sourcing /cfg/fast.lua",
    "045.121  005.000  005.000: sourcing /cfg/slowest.lua",
    "120.500  120.500: --- NVIM STARTED ---",
  }

  local total, entries = startup.parse(log)

  -- Total comes from the "NVIM STARTED" clock, not the max sourcing clock.
  H.eq(total, 120.5, "parse: total from NVIM STARTED line")

  -- Only the three-column "sourcing" lines become entries.
  H.eq(#entries, 3, "parse: one entry per sourced script")

  -- Entries are sorted by self time, slowest first.
  H.eq(entries[1].self_ms, 5.0, "parse: slowest script first")
  H.match(entries[1].event, "slowest", "parse: slowest entry keeps its label")
  H.eq(entries[#entries].self_ms, 0.4, "parse: fastest script last")

  -- With no "NVIM STARTED" line, the total falls back to the max clock seen.
  local total2 = startup.parse({
    "000.010  000.010: event init",
    "050.000  001.000  001.000: sourcing /x.lua",
  })
  H.eq(total2, 50.0, "parse: total falls back to max clock")

  -- Header / non-numeric lines are ignored rather than parsed as entries.
  local _, only = startup.parse({ "times in msec", " clock   self:  sourced script" })
  H.eq(#only, 0, "parse: header lines yield no entries")

  -- ------------------------------------------------ the report arrives late

  -- A child editor with real keys: the benchmark's end is faked (no second Neovim is started by it), the report
  -- comes while the user is typing.
  local child = vim.fn.jobstart(
    { vim.v.progpath, "--clean", "--headless", "--embed", "-n", "-i", "NONE" },
    { rpc = true }
  )
  H.ok(child > 0, "late report: the child editor started")
  local function lua(code, ...)
    return vim.rpcrequest(child, "nvim_exec_lua", code, { ... })
  end
  local function input(keys)
    vim.rpcrequest(child, "nvim_input", keys)
  end
  local function settle(condition)
    return vim.wait(5000, function()
      return lua("return " .. condition)
    end, 20)
  end

  local ran, run_err = pcall(function()
    lua(
      [[
        vim.o.runtimepath = ...
        _G.told = {}
        vim.notify = function(msg)
          told[#told + 1] = tostring(msg)
        end
        vim.system = function(cmd, _, on_exit)
          vim.fn.writefile({ "010.000  010.000: --- NVIM STARTED ---" }, cmd[4])
          vim.defer_fn(function()
            on_exit({ code = 0 })
          end, 200)
        end
        function _G.reports()
          return #vim.tbl_filter(function(buf)
            return vim.bo[buf].filetype == "startup-benchmark"
          end, vim.api.nvim_list_bufs())
        end
      ]],
      vim.o.runtimepath
    )

    -- Insert mode: the report opens, the typed text still lands in the user's buffer.
    lua([[_G.mine = vim.api.nvim_get_current_buf()]])
    lua([[require("debugging.tools.startup").startup({})]])
    input("i")
    H.ok(settle("reports() == 1"), "late report: it is shown while the user types")
    input("typed<Esc>")
    H.ok(settle("vim.api.nvim_get_mode().mode == 'n'"), "late report: back in normal mode")
    H.eq(
      lua([[return vim.api.nvim_buf_get_lines(mine, 0, -1, false)[1] ]]),
      "typed",
      "late report: the keys reach the buffer that was being typed in"
    )

    -- Up to Neovim 0.12 the command-line window takes no split: the report is a notification, not an error. Since 0.13
    -- it is a window like any other, and the report opens in a split.
    lua([[vim.cmd("only!") told = {} vim.v.errmsg = ""]])
    lua([[require("debugging.tools.startup").startup({})]])
    input("q:")
    if vim.fn.has("nvim-0.13") == 1 then
      H.ok(settle("reports() == 1"), "late report: the command-line window takes the split")
    else
      H.ok(
        settle([[table.concat(told, " "):find("Startup Benchmark", 1, true) ~= nil]]),
        "late report: the command-line window gets it as a notification"
      )
    end
    H.eq(lua([[return vim.v.errmsg]]), "", "late report: no error from the command-line window")
  end)
  vim.fn.jobstop(child)
  if not ran then
    error(run_err, 0)
  end
end
