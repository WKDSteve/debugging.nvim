---@module 'debugging.actions.module_reload'
--- Reload the Lua module of the current buffer via :Debug module reload.

local notify = require("lib.nvim.notify").create("[debugging.module_reload]")
local get_module_path = require("lib.nvim.lua_ls.get_module_path")

local M = {}

---@internal
---Convert a buffer file path to its Lua module name.
---@param filepath string  Absolute path to a .lua file
---@return string|nil module_name
---@return string|nil error_msg
local function path_to_module(filepath)
  filepath = vim.fn.fnamemodify(filepath, ":p")
  local module_name = get_module_path(filepath)
  if not module_name then
    return nil, "file is not inside a lua/ directory"
  end
  return module_name
end

---@internal
---The file a function or chunk was compiled from, nil when it was not read from a file.
---@param fn function
---@return string|nil
local function source_of(fn)
  local source = debug.getinfo(fn, "S").source
  if source:sub(1, 1) ~= "@" then
    return nil
  end
  return vim.fn.fnamemodify(source:sub(2), ":p")
end

---@internal
---The file the loaded module runs from, told by its own functions: those of a file named like the module (a module
---also hands on functions of others). nil when it has none (a table of data).
---@param module_name string
---@return string|nil
local function running_file(module_name)
  local mod = package.loaded[module_name]
  local tail = "/" .. module_name:gsub("%.", "/")

  local function own(value)
    local file = type(value) == "function" and source_of(value) or nil
    local path = file and file:gsub("\\", "/")
    if path and (vim.endswith(path, tail .. ".lua") or vim.endswith(path, tail .. "/init.lua")) then
      return file
    end
  end

  if type(mod) ~= "table" then
    return own(mod)
  end
  local meta = getmetatable(mod)
  local found = type(meta) == "table" and own(rawget(meta, "__call")) or nil
  for _, value in next, mod do
    found = found or own(value)
  end
  return found
end

---@internal
---The file `require` finds for a module, asked from its own searchers (they compile the file, they do not run it).
---@param module_name string
---@return string|nil
local function found_file(module_name)
  for _, searcher in ipairs(package.loaders) do
    local ok, loader = pcall(searcher, module_name)
    if ok and type(loader) == "function" then
      return source_of(loader)
    end
  end
end

---@internal
---Clear caches and re-require a module by name.
---@param module_name string
---@return boolean ok
---@return any result_or_err
local function reload_module(module_name)
  package.loaded[module_name] = nil
  if vim.loader then
    local fp = vim.api.nvim_buf_get_name(0)
    pcall(vim.loader.reset, fp)
  end
  return pcall(require, module_name)
end

---@internal
---Say what was loaded. "Reloaded" is only said when it is the copy that was running before; `require` takes the first
---one on its path, which need not be that one, nor the file of the buffer.
---@param module_name string
---@param was_loaded boolean
---@param before string|nil  the file the running module came from
---@param now string|nil  the file that was loaded
---@param buffer_file string
local function report(module_name, was_loaded, before, now, buffer_file)
  local same_path = require("lib.nvim.fs.same_path")
  local function same(a, b)
    return a ~= nil and b ~= nil and same_path(a, b, { realpath = true })
  end
  local function shown(path)
    return (vim.fn.fnamemodify(path, ":~"):gsub("\\", "/"))
  end

  local is_buffer = same(now, buffer_file)
  local where = now and shown(now) or "an unknown source"
  -- a module without a function of its own does not tell where it came from: then the buffer's file decides
  local reloaded = was_loaded and (before and same(before, now) or (not before and is_buffer))
  local message
  if reloaded then
    message = "✓ Reloaded: " .. module_name
    if not is_buffer then
      message = ("%s from %s (not the file of this buffer)"):format(message, where)
    end
  else
    message = ("✓ Loaded: %s from %s"):format(module_name, where)
    if not was_loaded then
      message = message .. " (it was not loaded before)"
    elseif before then
      message = ("%s (the copy running before came from %s)"):format(message, shown(before))
    else
      message = message .. " (not the file of this buffer)"
    end
  end

  if is_buffer and (reloaded or not was_loaded) then
    notify.info(message)
  else
    notify.warn(message)
  end
end

---Reload the Lua module that corresponds to the current buffer.
---Called by :Debug module reload.
---@return nil
function M.reload_current()
  local filepath = vim.api.nvim_buf_get_name(0)

  if not filepath:match("%.lua$") then
    notify.warn("Current buffer is not a Lua file")
    return
  end

  local module_name, err = path_to_module(filepath)
  if not module_name then
    notify.error("Could not determine module name: " .. (err or "unknown"))
    return
  end

  notify.info("Reloading: " .. module_name)

  local was_loaded = package.loaded[module_name] ~= nil
  local before = running_file(module_name)

  local ok, result = reload_module(module_name)
  if ok then
    local now = running_file(module_name) or found_file(module_name)
    report(module_name, was_loaded, before, now, vim.fn.fnamemodify(filepath, ":p"))
  else
    notify.error("✗ Error reloading " .. module_name .. ": " .. tostring(result))
  end
end

return M
