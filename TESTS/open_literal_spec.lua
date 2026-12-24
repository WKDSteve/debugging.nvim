-- TESTS/open_literal_spec.lua -- a file is opened by its real name, whatever characters the name holds.

local windows = vim.fn.has("win32") == 1
---@type string[]
local names = {
  "plain.md",
  "with space.md",
  "ümläut.md",
  "$LITERAL_NAME.md",
  "`mkdir marker`.md",
  "+x.md",
  "50%.md",
  "#1.md",
  "[1].md",
}
if not windows then
  table.insert(names, "line\nbreak.md") -- no file can have this name on Windows
end

local work, cwd

---@param rel string
---@return string
local function put(rel)
  local path = work .. "/" .. rel
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  local f = assert(io.open(path, "wb"))
  f:write("one\ntwo\nthree\n")
  f:close()
  return path
end

---The name of the buffer in the current window.
---@return string
local function shown()
  return vim.fs.normalize(vim.api.nvim_buf_get_name(0), { expand_env = false })
end

---Whether a name was read as syntax: that makes this folder.
---@return boolean
local function marked()
  return vim.uv.fs_stat(work .. "/marker") ~= nil
end

local function begin()
  cwd = vim.fn.getcwd()
  work = vim.fn.tempname()
  vim.fn.mkdir(work, "p")
  work = vim.fs.normalize(assert(vim.uv.fs_realpath(work)), { expand_env = false })
  vim.api.nvim_set_current_dir(work)
  vim.env.LITERAL_NAME = "expanded"
end

local function finish()
  vim.env.LITERAL_NAME = nil
  vim.api.nvim_set_current_dir(cwd)
  vim.fn.delete(work, "rf")
end

return function(H)
  begin()
  local ok, err = pcall(function()
    local inline_debug = require("debugging.markdown.inline_debug")
    local proc_trace = require("debugging.tools.proc_trace")
    local log
    package.loaded["lib.nvim.system.proc_trace"] = {
      log_path = function()
        return log
      end,
    }
    for _, name in ipairs(names) do
      log = put(name)
      inline_debug.out_path = log
      H.ok(inline_debug.open_log(), "markdown log: " .. name)
      H.eq(shown(), log, "markdown log")
      vim.cmd("tabclose")
      proc_trace.open_log()
      H.eq(shown(), log, "proc log")
      vim.cmd("tabclose")
      H.eq(marked(), false, "nothing ran: " .. name)
    end
  end)
  finish()
  assert(ok, err)
end
