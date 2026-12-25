# Architecture

```
docs/BINDINGS.md             Cheatsheet: every keymap, :Debug action, autocmd
scripts/watch-nvim-procs.ps1  Bundled external process-tree watcher (Windows)
plugin/debugging.lua          Load guard (vim.g.loaded_debugging)
lua/debugging/
  init.lua                    setup() — feature gating + bindings registration
  @types/init.lua             LuaLS type definitions
  config/
    DEFAULTS.lua              Immutable defaults
    KEYMAP_ACTIONS.lua        Names of the views keymap actions (config schema
                              and bindings/keymaps.lua read the same list)
    init.lua                  Merge + access to active config
  commands.lua                :Debug dispatch + two-level completion (logic only)
  command_args.lua            Argument slots of the :Debug routes (completion, help)
  command_descs.lua           One-line description of each :Debug route
  health.lua                  :checkhealth debugging
  bindings/                   Every user-facing trigger — registration only
    @types/init.lua             Dbg.ActionFn, Dbg.Bindings.RegistryEntry
    init.lua                    orchestrates usercmds/keymaps
    usercmds.lua                registers the single :Debug user command
    keymaps.lua                 views subsystem normal-mode keymaps (declared
                                through lib.nvim's keymap registry, which also
                                supplies the optional which-key group label)
  views/                      recent-messages popup (recent.lua), :messages capture, window close; keymap/recent config
  actions/                    action logic invoked by the :Debug dispatcher
    reports.lua               buf/tab/win reports (lib.nvim.buf_win_tab.*)
    module_reload.lua         reload Lua module of the current buffer
    neotree_safety.lua        opt-in Neo-tree bridge (pcall-guarded)
    neotest.lua               :Debug neotest — adapter/root/file/discovery reports
    filetree.lua              :Debug filetree — what filetree.nvim's own tree holds open
  autocmds/
    @types/init.lua           Dbg.Autocmds.SourceItem/SourceOpts
    runtime.lua               live nvim_get_autocmds view
    sources.lua               static source-code audit (Tree-sitter + text
                              fallback; walk via lib.nvim.fs.collect_recursive,
                              cached per root via lib.nvim.cache.memory;
                              sources-vs-runtime `all`)
  tools/
    @types/init.lua           Dbg.Tools.ProcTraceOpts
    buffer_inspector/         buffer / window / tab option/state inspection
    cursor/state.lua          cursor/window/buffer state
    vardump/                  recursive Lua value dump
    startup.lua               :Debug performance startup — --startuptime benchmark
    proc_trace.lua            :Debug proc — freeze diagnosis (delegates to
                              lib.nvim.system.proc_trace; drives the bundled
                              watcher script for `proc watch`)
  terminals/keylogger.lua     terminal keylogger
  nvim_options/indent_helpers.lua   indent diagnostics
  markdown/inline_debug.lua   markdown inline-highlight debug
```

Each leaf module exposes plain action functions; `bindings/usercmds.lua` is
the only place that registers a user command. lib.nvim provides notify,
`buf_win_tab.*`, `fs.*` (including `collect_recursive`, the directory walker
behind `autocmds sources`), `cache.memory` (the TTL cache behind the same
scan), `window.*` (`make_scratch`/`open_scratch_split`/`tag` back the float
overview, report scratch buffers, and window-tag lookup), `cross`, `lazy`,
`normalize`, `system.proc_trace`, and the `usercmd` registration
wrapper (which pcalls its callback and reports failures).

Tests live in [TESTS](../TESTS/README.md) and cover the parts where a silent
wrong answer is plausible — the config merge, the `autocmds sources` text
parsers, and `:Debug` dispatch/completion.
