---@module 'debugging.markdown.inline_debug'
--- Diagnose inline-code highlighting in Markdown buffers.
---
--- Robust collector for diagnostic information about inline-code highlighting
--- in Markdown buffers. Writes a timestamped log to stdpath("data")/debuglog/
--- markdown_inline and provides a user command. Uses only non-deprecated
--- LSP/highlight APIs, guarded with pcall throughout, and makes file I/O and
--- API access robust across Neovim versions.

local notify = require("lib.nvim.notify").create("[debugging.markdown.inline_debug]")

local M = {}

local debugfolder = vim.fn.stdpath("data") .. "/debuglog/markdown_inline"

--------------------------------------------------------------------------------
-- get_timestamp
--------------------------------------------------------------------------------
--- Return a timestamp suitable for filenames (seconds precision).
--- Always returns a string (explicit tostring) so static analyzers see a consistent type.
---@internal
---@return string timestamp_string
local function get_timestamp()
  local now_sec = math.floor(os.time())
  return tostring(os.date("%Y%m%d-%H%M%S", now_sec))
end

--- Safe pcall wrapper that returns (ok:boolean, result_or_err:string)
---@internal
---@param fn function
---@return boolean, any|string
local function safe_call(fn)
  local ok, res = pcall(fn)
  if ok then
    return true, res
  end
  return false, tostring(res)
end

--- Write `content` to a log file that does not exist yet. The names have a
--- resolution of one second: a second log within it takes `-2`, `-3`, ... and
--- does not replace the first. The exclusive create leaves no other Neovim room
--- to take the same name, and removes what a failed write left behind.
---@internal
---@param stem string  file name without the extension
---@param content string
---@return string|nil path  nil when nothing was written
---@return string|nil err
local function write_new_log(stem, content)
  local create = require("lib.nvim.fs.create_exclusive")
  local join = require("lib.nvim.fs.path").joinpath
  local path = join({ debugfolder, stem .. ".log" })
  local n = 1
  while true do
    local ok, err = create(path, content)
    if ok then
      return path
    end
    if not create.is_exists(err) then
      return nil, ("failed to write log file '%s': %s"):format(path, tostring(err))
    end
    n = n + 1
    path = join({ debugfolder, ("%s-%d.log"):format(stem, n) })
  end
end

--- Simple serializer for logging; prefers vim.inspect when available.
---@internal
---@param v any
---@return string
local function dump(v)
  local ok, inspect = pcall(require, "vim.inspect")
  if ok and inspect then
    return inspect(v, { depth = 5 })
  end
  if type(v) == "table" then
    local parts = {}
    for k, val in pairs(v) do
      table.insert(parts, tostring(k) .. "=" .. tostring(val))
    end
    return "{" .. table.concat(parts, ", ") .. "}"
  end
  return tostring(v)
end

--- Get highlight definition by name with compatibility and safe pcall.
--- Uses only the modern `nvim_get_hl` when available to avoid deprecated APIs.
---@internal
---@param name string
---@return table|string hl_or_err  -- returns a table on success or an error string on failure
local function get_highlight(name)
  if type(vim.api.nvim_get_hl) ~= "function" then
    return "<error: vim.api.nvim_get_hl not available on this Neovim build>"
  end

  local ok, res = pcall(function()
    -- call with link=true so returned table may include a `link` field resolved by Neovim
    return vim.api.nvim_get_hl(0, { name = name, link = true })
  end)

  if not ok then
    return ("<error: %s>"):format(tostring(res))
  end

  return res
end

--- Return a list of interesting highlight groups.
---@internal
---@return string[]
local function interesting_hl_groups()
  return {
    "markdownCode",
    "markdownCodeDelimiter",
    "MarkdownInlineCode",
    "@markup.raw",
    "@markup.raw.block",
    "@markup.fenced_code.block",
    "@markup.raw.inline",
    "@markup.raw.inline.markdown_inline",
    "@text.literal",
    "@text.literal.markdown_inline",
    "@markup.raw.delimiter",
    "@punctuation.delimiter.markdown",
    "@punctuation.delimiter.markdown_inline",
    "Comment",
    "String",
    "Constant",
    "Special",
    "DiagnosticWarn",
    "Normal",
  }
end

--- The parser that highlights `bufnr`, read from the highlighter registry.
--- Read-only on purpose: `vim.treesitter.get_parser()` creates a parser and
--- attaches it to the buffer (`nvim_buf_attach`) when there is none, and with
--- an explicit language it replaces the buffer's cached parser of another
--- language -- a diagnosis would create the very state it reports. Read via
--- `package.loaded`: indexing `vim.treesitter.highlighter` loads the module,
--- and while it is not loaded no buffer has a highlighter.
--- A parser attached only for folds or indent has no public read-only
--- accessor, so it is not reported.
---@internal
---@param bufnr number
---@return table|nil tree  -- the highlighter's LanguageTree, nil when none runs
local function active_highlighter_tree(bufnr)
  local highlighter = package.loaded["vim.treesitter.highlighter"]
  if type(highlighter) ~= "table" or type(highlighter.active) ~= "table" then
    return nil
  end
  local active = highlighter.active[bufnr]
  if type(active) ~= "table" or type(active.tree) ~= "table" then
    return nil
  end
  return active.tree
end

--- Collect Treesitter info for buffer (best-effort, read-only).
--- Uses only Neovim's core `vim.treesitter` API: nvim-treesitter's
--- `parsers.has_parser` / `parsers.get_parser` are gone on its main branch,
--- and the core API answers the same questions without the plugin.
--- `has_parser`: a parser for `lang` is installed and loads. `parser_attached`:
--- Tree-sitter highlights the buffer; `attached_lang` is that parser's
--- language (it can differ from `lang` when highlighting was started with an
--- explicit language).
---@internal
---@param bufnr number
---@return table info  -- filetype, lang, parsers_available, parsers_error?, has_parser, parser_attached, attached_lang?
local function collect_treesitter_info(bufnr)
  local info = {}
  info.filetype = vim.bo[bufnr].filetype
  local language = vim.treesitter and vim.treesitter.language
  if type(language) ~= "table" or type(language.add) ~= "function" then
    info.parsers_available = false
    info.parsers_error = "vim.treesitter.language is not available"
    info.has_parser = false
    info.parser_attached = false
    return info
  end
  info.parsers_available = true

  local ok_lang, lang = safe_call(function()
    return language.get_lang(info.filetype)
  end)
  -- 0.9's get_lang() returns nil for a filetype nobody registered; 0.10+ falls
  -- back to the filetype, and to the main part of a composite one
  -- ("markdown.pandoc" -> "markdown"). Mirror that so every version probes
  -- the same language.
  if not (ok_lang and type(lang) == "string" and lang ~= "") then
    lang = info.filetype:match("^[^.]*")
  end
  info.lang = lang

  -- Loads the parser library if one is installed: process-wide and idempotent,
  -- nothing is attached to the buffer. `language.add` throws on 0.9/0.10 and
  -- returns nil, err on 0.11+ when the parser is missing; `language.inspect`
  -- throws on every version unless the language is loaded, so it is the
  -- version-independent probe.
  pcall(language.add, info.lang)
  info.has_parser = info.lang ~= "" and (pcall(language.inspect, info.lang)) or false

  local tree = active_highlighter_tree(bufnr)
  info.parser_attached = tree ~= nil
  if tree ~= nil then
    local ok_tree_lang, tree_lang = pcall(function()
      return tree:lang()
    end)
    info.attached_lang = ok_tree_lang and tree_lang or nil
  end
  return info
end

--------------------------------------------------------------------------------
-- collect_lsp_info
--------------------------------------------------------------------------------
--- Collect every LSP client, each flagged with whether it is attached to `bufnr`.
--- Deliberately unfiltered: a debug log is better off showing a client too many than
--- missing the one that misbehaves; `attached` says which ones actually serve the
--- buffer (from `vim.lsp.get_clients({ bufnr = bufnr })`, not from a capability guess).
--- Without the modern `vim.lsp.get_clients` API it returns an empty list rather than
--- calling deprecated functions.
---@internal
---@param bufnr number
---@return table info  -- table with `.clients` array or `.error` on failure
local function collect_lsp_info(bufnr)
  local result = {}

  if not (vim.lsp and type(vim.lsp.get_clients) == "function") then
    result.clients = {}
    return result
  end

  local ok, clients_or_err = pcall(vim.lsp.get_clients)
  if not ok then
    result.error = tostring(clients_or_err)
    return result
  end

  local attached_ids = {}
  local ok_buf, buf_clients = pcall(vim.lsp.get_clients, { bufnr = bufnr })
  if ok_buf and type(buf_clients) == "table" then
    for _, c in ipairs(buf_clients) do
      if c.id ~= nil then
        attached_ids[c.id] = true
      end
    end
  end

  local clients = {}
  for _, c in ipairs(clients_or_err) do
    table.insert(clients, {
      name = c.name,
      id = c.id or "<no-id>",
      attached = attached_ids[c.id] == true,
      -- attached_buffers may not be present; show what is available
      attached_buffers = c.attached_buffers or "<unknown>",
      workspace_folders = c.workspace_folders and vim.inspect(c.workspace_folders) or nil,
      server_capabilities = c.server_capabilities and vim.inspect(c.server_capabilities) or nil,
    })
  end

  result.clients = clients
  return result
end
---@internal
--- Collect buffer-local settings that may influence highlighting.
---@param bufnr number
---@return table
local function collect_buffer_info(bufnr)
  local b = {}
  b.bufnr = bufnr
  b.name = vim.api.nvim_buf_get_name(bufnr)
  b.filetype = vim.bo[bufnr].filetype
  b.syntax = vim.bo[bufnr].syntax
  b.buftype = vim.bo[bufnr].buftype
  b.modified = vim.bo[bufnr].modified
  b.readonly = vim.bo[bufnr].readonly
  b.line_count = vim.api.nvim_buf_line_count(bufnr)
  local ok_lines, lines = pcall(function()
    return vim.api.nvim_buf_get_lines(bufnr, 0, math.min(50, b.line_count), false)
  end)
  if ok_lines then
    b.lines_sample = table.concat(lines, "\n")
  else
    b.lines_sample = "<could not read lines>"
  end
  return b
end

--------------------------------------------------------------------------------
-- collect_autocmds
--------------------------------------------------------------------------------
--- Collect autocommands for the "MarkdownFencedFix" group.
--- The function may return either a table (autocmd list) or a string (fallback message)
--- depending on runtime API availability; the annotation reflects that.
--- This prevents diagnostics complaining about mismatched return types.
---@internal
---@return table|string autocmds_or_msg
local function collect_autocmds()
  if type(vim.api.nvim_get_autocmds) ~= "function" then
    -- API not present on older Neovim builds; return a descriptive fallback string.
    return "<nvim.api.nvim_get_autocmds not available on this Neovim>"
  end

  local ok, res = pcall(function()
    return vim.api.nvim_get_autocmds({ group = "MarkdownFencedFix" })
  end)

  if not ok then
    -- pcall failed; return the error string so caller can log it.
    return tostring(res)
  end

  return res
end
---@internal
--- Collect loaded modules that match keywords (best-effort).
---@return table
local function collect_loaded_modules()
  local mods = {}
  for k, _ in pairs(package.loaded) do
    if
      k:match("[Mm]arkdown")
      or k:match("[Hh]ighlight")
      or k:match("snacks")
      or k:match("fenced")
      or k:match("treesitter")
    then
      table.insert(mods, k)
    end
  end
  table.sort(mods)
  return mods
end

--- Main gather function; writes log and notifies user.
---@return boolean, string|nil  -- ok, errmsg_or_path
function M.gather()
  local ts = get_timestamp()
  M.timestamp = ts
  local bufnr = vim.api.nvim_get_current_buf()
  M.bufnr = bufnr
  M.results = {}

  M.results.env = {
    neovim_version = vim.version(),
    colorscheme = vim.g.colors_name,
    runtimepath = vim.o.runtimepath,
    termguicolors = vim.o.termguicolors,
    background = vim.o.background,
  }

  M.results.buffer = collect_buffer_info(bufnr)

  M.results.highlights = {}
  for _, name in ipairs(interesting_hl_groups()) do
    M.results.highlights[name] = get_highlight(name)
  end

  M.results.treesitter = collect_treesitter_info(bufnr)
  M.results.lsp = collect_lsp_info(bufnr)
  M.results.autocmds = collect_autocmds()
  M.results.loaded_modules = collect_loaded_modules()

  local syntax_on = false
  pcall(function()
    syntax_on = vim.fn.exists("syntax_on") == 1
  end)
  M.results.syntax_on = syntax_on

  local link_probe = {}
  local probe_names = { "MarkdownInlineCode", "markdownCode", "markdownCodeDelimiter" }
  for _, n in ipairs(probe_names) do
    link_probe[n] = get_highlight(n)
  end
  M.results.link_probe = link_probe

  local log_lines = {}
  table.insert(log_lines, ("Markdown Inline Highlight Debug - %s"):format(ts))
  table.insert(log_lines, "=== ENVIRONMENT ===")
  table.insert(log_lines, dump(M.results.env))
  table.insert(log_lines, "=== BUFFER ===")
  table.insert(log_lines, dump(M.results.buffer))
  table.insert(log_lines, "=== HIGHLIGHTS (selected) ===")
  for k, v in pairs(M.results.highlights) do
    table.insert(log_lines, ("%s => %s"):format(k, dump(v)))
  end
  table.insert(log_lines, "=== LINK PROBE ===")
  table.insert(log_lines, dump(M.results.link_probe))
  table.insert(log_lines, "=== TREESITTER ===")
  table.insert(log_lines, dump(M.results.treesitter))
  table.insert(log_lines, "=== LSP ===")
  table.insert(log_lines, dump(M.results.lsp))
  table.insert(log_lines, "=== AUTOCMDS 'MarkdownFencedFix' ===")
  table.insert(log_lines, dump(M.results.autocmds))
  table.insert(log_lines, "=== LOADED MODULES (filtered) ===")
  table.insert(log_lines, dump(M.results.loaded_modules))
  table.insert(log_lines, "=== SYNTAX ON? ===")
  table.insert(log_lines, dump(M.results.syntax_on))
  table.insert(log_lines, "")
  table.insert(log_lines, "=== SAMPLE TOP LINES OF BUFFER ===")
  table.insert(log_lines, M.results.buffer.lines_sample or "")

  -- Fixed: this used to call vim.fn.mkdir(debugfolder) without "p". On a
  -- machine where stdpath("data")/debuglog does not exist yet (e.g. a fresh
  -- profile), that raised an uncaught E739 and crashed `:Debug markdown
  -- inline` outright -- mkdir() only raises instead of returning 0 when an
  -- intermediate parent is missing and "p" was not passed. "p" narrows that,
  -- it doesn't remove it: permission denied, or a plain file already sitting
  -- where the directory should go, still raises -- pcall it at this system
  -- boundary so it reports through this function's (ok, err) contract too.
  local ok_mkdir, mkdir_err = pcall(vim.fn.mkdir, debugfolder, "p")
  if not ok_mkdir then
    return false,
      ("failed to create debug log directory '%s': %s"):format(debugfolder, tostring(mkdir_err))
  end
  local out_path, write_err = write_new_log("debuglog_" .. ts, table.concat(log_lines, "\n"))
  if not out_path then
    return false, write_err
  end
  -- only a log that was written: `open_log()` opens this one
  M.out_path = out_path

  notify.info(("wrote debug log to %s"):format(out_path))

  -- Quick echo summary in command line. Values are interpolated into a
  -- single-quoted Vimscript string built via vim.cmd(), so any single quote
  -- in them (a colorscheme/filetype name is not actually guaranteed free of
  -- one) must be doubled per Vimscript's own escaping rule -- otherwise it
  -- closes the string early and the rest is parsed as ex-commands.
  local function esc_squote(s)
    return (tostring(s):gsub("'", "''"))
  end
  local quick = {
    ("buf=%d"):format(bufnr),
    ("filetype=%s"):format(esc_squote(M.results.buffer.filetype or "<nil>")),
    ("colorscheme=%s"):format(esc_squote(M.results.env.colorscheme or "<nil>")),
    ("termguicolors=%s"):format(tostring(M.results.env.termguicolors)),
    ("syntax_on=%s"):format(tostring(M.results.syntax_on)),
  }
  vim.cmd(("echohl ModeMsg | echo '%s' | echohl None"):format(table.concat(quick, " | ")))

  return true, out_path
end

--- Open the generated log in a new tab buffer (safe).
---@return boolean, string|nil
function M.open_log()
  if not M.out_path then
    return false, "no log file found; run gather() first"
  end
  local ok, res = pcall(function()
    vim.cmd("tabnew")
    require("lib.nvim.buffer.open_literal")(M.out_path, { mods = { silent = true } })
    vim.bo.readonly = true
    vim.bo.bufhidden = "wipe"
  end)
  if not ok then
    return false, tostring(res)
  end
  return true, M.out_path
end

--- Collectors behind `M.gather()`, exposed for `TESTS/markdown_spec.lua`.
--- Not part of the public API; may change shape without notice.
M._internal = {
  collect_treesitter_info = collect_treesitter_info,
  collect_lsp_info = collect_lsp_info,
}

return M
