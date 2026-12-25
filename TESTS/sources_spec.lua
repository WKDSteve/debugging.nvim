-- TESTS/sources_spec.lua
-- Covers the pure parsers behind `:Debug autocmds sources`
-- (debugging.autocmds.sources) plus the argument completion.

return function(H)
  local sources = require("debugging.autocmds.sources")
  local P = sources._internal

  -- ---------------------------------------------------------------- events

  -- A single quoted event: the gmatch pass finds it, no fallback needed.
  H.eq_list(P.normalize_events([["BufEnter"]]), { "BufEnter" }, "normalize: single event")

  -- A table of events comes back sorted, so report grouping is stable
  -- regardless of the order they were written in the source file.
  H.eq_list(
    P.normalize_events([[{ "BufWritePost", "BufEnter", "VimEnter" }]]),
    { "BufEnter", "BufWritePost", "VimEnter" },
    "normalize: table of events is sorted"
  )

  -- Nothing quoted (e.g. a variable holding the events) yields no events
  -- rather than a bogus entry.
  H.eq_list(P.normalize_events("my_events"), {}, "normalize: unquoted arg yields nothing")

  -- ------------------------------------------------------------ brace block

  -- The block ends at the *matching* brace, not the first one, so nested
  -- tables in the callback stay part of the implementation text.
  local lines = {
    'vim.api.nvim_create_autocmd("BufEnter", {',
    "  group = grp,",
    "  callback = function()",
    "    local opts = { a = 1 }",
    "  end,",
    "})",
    "local after = true",
  }
  local brace = assert(lines[1]:find("{"), "the fixture's first line opens a block")
  local impl, last = P.read_brace_block(lines, 1, brace)
  H.eq(last, 6, "brace block: ends on the matching closing brace")
  H.match(impl, "local opts = { a = 1 }", "brace block: keeps nested table")
  H.ok(not impl:match("local after"), "brace block: stops before following code")

  -- Unbalanced input must terminate at EOF instead of looping.
  local open_impl, open_last = P.read_brace_block({ "foo({", "  bar," }, 1, 5)
  H.eq(open_last, 2, "brace block: unterminated block stops at last line")
  H.match(open_impl, "bar", "brace block: unterminated block still returns text")

  -- ------------------------------------------------------------------ args

  local def = P.parse_args("")
  H.eq(def.event, nil, "parse_args: no event filter by default")
  H.eq(def.sort, "source", "parse_args: default sort")
  H.eq(def.show_impl, true, "parse_args: impl shown by default")
  H.eq(def.show_summary, true, "parse_args: summary shown by default")
  H.eq(def.refresh, false, "parse_args: cache used by default")

  local opts = P.parse_args("event=BufEnter sort=frequency impl=false refresh=true")
  H.eq(opts.event, "BufEnter", "parse_args: event filter")
  H.eq(opts.sort, "frequency", "parse_args: sort override")
  H.eq(opts.show_impl, false, "parse_args: impl=false")
  H.eq(opts.refresh, true, "parse_args: refresh=true")

  -- Only the literal string "false" disables a flag; anything else is truthy.
  H.eq(P.parse_args("summary=0").show_summary, true, "parse_args: only 'false' disables")

  -- Unknown keys are ignored rather than poisoning the option table.
  H.eq(P.parse_args("bogus=1").sort, "source", "parse_args: unknown key ignored")

  -- The command joins its words with a blank, so a directory with a blank arrives as several words.
  opts = P.parse_args("event=BufEnter root=/srv/My Config/lua qf=true")
  H.eq(opts.root, "/srv/My Config/lua", "parse_args: root= with a blank in it")
  H.eq(opts.event, "BufEnter", "parse_args: the key before root= is kept")
  H.eq(opts.quickfix, true, "parse_args: the key after root= is kept")
  H.eq(
    P.parse_args("event=BufEnter stray").event,
    "BufEnter",
    "parse_args: a stray word is no value"
  )

  -- The quickfix flag defaults off and is opt-in via qf=true.
  H.eq(P.parse_args("").quickfix, false, "parse_args: quickfix off by default")
  H.eq(P.parse_args("qf=true").quickfix, true, "parse_args: qf=true enables quickfix")
  H.eq(P.parse_args("qf=false").quickfix, false, "parse_args: qf=false disables quickfix")

  -- ------------------------------------------------------ autocmd fn matching

  -- Both the bare and the vim.api-qualified call names are recognised, and
  -- unrelated names (or a lookalike prefix) are not.
  H.ok(P.is_autocmd_name("nvim_create_autocmd"), "is_autocmd_name: bare call")
  H.ok(P.is_autocmd_name("vim.api.nvim_create_autocmd"), "is_autocmd_name: qualified call")
  H.ok(not P.is_autocmd_name("nvim_create_augroup"), "is_autocmd_name: rejects augroup")
  H.ok(
    not P.is_autocmd_name("my_nvim_create_autocmd_wrapper"),
    "is_autocmd_name: rejects suffix lookalike"
  )

  -- ------------------------------------------------------------ completion

  local ev = sources.complete("event=Buf")
  H.ok(#ev > 0, "complete: event= yields candidates")
  H.match(ev[1], "^event=Buf", "complete: event= candidates keep the key prefix")

  local sorts = sources.complete("sort=")
  H.eq_list(sorts, { "sort=source", "sort=event", "sort=frequency" }, "complete: all sort modes")

  local keys = sources.complete("ro")
  H.eq_list(keys, { "root=" }, "complete: bare arglead completes the key itself")

  -- --------------------------------------------------------------- end-to-end

  -- A real scan over a temp tree: proves scan_dir/scan_file wire the parsers
  -- together and that `root=` is honoured.
  local root = H.tmpfile("lua/plug/au.lua", {
    "local grp = vim.api.nvim_create_augroup('T', { clear = true })",
    'vim.api.nvim_create_autocmd({ "BufWritePost", "BufEnter" }, {',
    "  group = grp,",
    "  callback = function() end,",
    "})",
  })
  H.tmpfile("lua/plug/ignored.txt", { 'vim.api.nvim_create_autocmd("VimEnter", {})' }, root)

  sources.run("root=" .. root .. " refresh=true")
  local out = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  vim.cmd("bwipeout!")

  H.match(out, "BufEnter", "run: reports the events found")
  H.match(out, "BufWritePost", "run: reports every event of a multi-event call")
  H.match(out, "au%.lua", "run: reports the defining file")
  H.ok(not out:match("VimEnter"), "run: skips non-.lua files")

  -- Filtering to one event drops the others from the report body.
  sources.run("root=" .. root .. " event=BufEnter refresh=true")
  local filtered = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  vim.cmd("bwipeout!")
  H.match(filtered, "BufEnter", "run: event filter keeps the requested event")

  -- A root that does not exist must not blow up (it notifies and returns).
  -- The notify is stubbed out so the expected error does not reach stderr and
  -- make a passing run look broken.
  local missing = root .. "/does/not/exist"
  local win_before = #vim.api.nvim_list_wins()
  local orig_notify, notified = vim.notify, nil
  -- A test double over typed `vim.*` surface: replacing the field is the
  -- point of the case, not a second definition of it.
  ---@diagnostic disable-next-line: duplicate-set-field
  vim.notify = function(msg)
    notified = tostring(msg)
  end
  local ok, err = pcall(sources.run, "root=" .. missing .. " refresh=true")
  vim.notify = orig_notify
  H.ok(ok, "run: missing root does not raise: " .. tostring(err))
  H.eq(#vim.api.nvim_list_wins(), win_before, "run: missing root opens no window")
  H.match(notified or "", "not a directory", "run: missing root is reported")

  -- ----------------------------------------------------------- quote styles

  -- Lua has two string quotes; a config that writes 'BufEnter' must show up under that event too.
  H.eq_list(P.normalize_events("'BufEnter'"), { "BufEnter" }, "normalize_events: single quotes")
  H.eq_list(
    P.normalize_events([[{ 'BufWritePre', "BufAdd" }]]),
    { "BufAdd", "BufWritePre" },
    "normalize_events: mixed quotes in one table"
  )
  local quoted = H.tmpfile("lua/plug/single.lua", {
    "vim.api.nvim_create_autocmd('InsertLeave', { callback = function() end })",
  })
  sources.run("root=" .. quoted .. " event=InsertLeave refresh=true")
  local single = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  vim.cmd("bwipeout!")
  H.match(single, "single%.lua:1", "run: a single-quoted event is found by event=")

  -- ------------------------------------------------------------- select_items

  -- ERR-54: `select_items` receives a live reference into the cached scan
  -- (get_scan()/scan_cache hand back their tables unchanged) -- it must sort
  -- a copy, never that shared table itself, or a `sort=event`/`sort=frequency`
  -- report would permanently reorder every other consumer's view within the
  -- cache TTL.
  local unsorted = {
    { events = { "ZEvent" }, path = "z.lua", line = 1 },
    { events = { "AEvent" }, path = "a.lua", line = 1 },
    { events = { "MEvent" }, path = "m.lua", line = 1 },
  }
  local original_order = { unsorted[1].path, unsorted[2].path, unsorted[3].path }

  local sorted = P.select_items({ sort = "event" }, {}, unsorted)
  H.eq_list(
    { sorted[1].path, sorted[2].path, sorted[3].path },
    { "a.lua", "m.lua", "z.lua" },
    "select_items: sort=event orders the returned items"
  )
  H.eq_list(
    { unsorted[1].path, unsorted[2].path, unsorted[3].path },
    original_order,
    "select_items: the source table itself is left in its original order"
  )

  -- sort=frequency: the call sites of the event with the most of them come first. Every site is listed once,
  -- so counting sites per `path:line` would leave all weights equal and order nothing.
  local rare = { events = { "BufAdd" }, path = "a.lua", line = 1 }
  local busy1 = { events = { "BufEnter" }, path = "b.lua", line = 9 }
  local busy2 = { events = { "BufEnter" }, path = "b.lua", line = 2 }
  local multi = { events = { "BufAdd", "BufEnter" }, path = "c.lua", line = 1 }
  local by_event = { BufAdd = { rare, multi }, BufEnter = { busy1, busy2, multi } }
  local ranked = P.select_items({ sort = "frequency" }, by_event, { rare, busy1, multi, busy2 })
  H.eq_list(
    vim.tbl_map(function(item)
      return item.path .. ":" .. item.line
    end, ranked),
    { "c.lua:1", "b.lua:2", "b.lua:9", "a.lua:1" },
    "select_items: sort=frequency ranks by how busy the event is"
  )
end
