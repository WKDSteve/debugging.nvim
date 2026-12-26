# Contributing to debugging.nvim

Thank you for your interest! Bugs, ideas and questions are welcome in the
[issue tracker](https://github.com/WKDSteve/debugging.nvim/issues); pull
requests very welcome.

## Getting the repository into a session

Clone it and either symlink the checkout into your plugin directory or add it to
the runtime path directly:

```lua
vim.opt.rtp:prepend("/path/to/debugging.nvim")
require("debugging").setup({})
```

## Ground rules

- Lua only, idiomatic Neovim Lua. 2-space indentation.
- **A debugging tool must not be the thing that breaks the session.** Everything
  here runs inside an editor that is, by assumption, already misbehaving. Wrap
  buffer and API access in `pcall`, never leave a wrapped function unrestored,
  and make every tracer stoppable from a command that does not depend on the
  tracer working.
- **Every category is gated by a feature flag**, and the flag is checked before
  the category is registered — that is what makes `:Debug <Tab>` a report on the
  current session rather than a static catalogue. A category that registers
  unconditionally and then errors is a bug even if the error message is good.
- Nothing platform-specific outside a module that says so in its name or its
  header. `:Debug proc watch` is Windows-only and declares it; the in-process
  tracer beside it is not.
- Commands are registered through `lib.nvim.bindings.usercmd.composer`, never
  with a bare `nvim_create_user_command`. Two-level completion is the point of
  the plugin.
- Descriptive commit messages.

## Project layout

| Path | Contains |
| --- | --- |
| `lua/debugging/commands.lua` | The `:Debug` dispatcher and completion |
| `lua/debugging/bindings/` | Registration of the `:Debug` route tree and the view keymaps |
| `lua/debugging/views/` | The recent-messages popup and the `:messages` capture |
| `lua/debugging/autocmds/` | The live registry reader, the Tree-sitter source audit, and the diff |
| `lua/debugging/actions/` | Reports, module reload, neotest, filetree and Neo-tree actions |
| `lua/debugging/tools/` | Inspectors, cursor state, value dump, process tracing, startup benchmark |
| `lua/debugging/terminals/` | The terminal keylogger |
| `lua/debugging/markdown/`, `nvim_options/` | The narrower diagnostics |
| `lua/debugging/config/` | Defaults, feature flags, `setup()` validation |
| `lua/debugging/health.lua` | `:checkhealth debugging` |
| `docs/` | Everything the README links to |
| `TESTS/` | The spec suite |

## Adding a category or an action

1. Implement it as a module that returns data, and keep the rendering separate —
   a report that returns a table can be tested; one that writes to a buffer
   cannot.
2. Add a feature flag to `lua/debugging/config/DEFAULTS.lua` (a static boolean)
   and to the known keys in `lua/debugging/config/init.lua`.
3. Register the category in `lua/debugging/commands.lua` (`build_registry` and
   the order list in `enabled_categories`), with its argument completion in
   `command_args.lua` and its description in `command_descs.lua`;
   `bindings/usercmds.lua` builds the routes from that registry.
4. If it has a prerequisite, make `health.lua` report when it is missing.
5. Add a spec under `TESTS/`, including the case where the prerequisite is
   missing.
6. Document it in [`commands.md`](commands.md), the matching page under
   [`FEATURES/`](FEATURES/README.md), and [`BINDINGS.md`](BINDINGS.md).

## Tests

`TESTS/` is a headless suite on its own `TESTS/harness.lua`, run by
[testing.nvim](https://github.com/WKDSteve/testing.nvim) via
`bash scripts/test.sh` (see `TESTS/README.md`). [GitHub Actions](../.github/workflows/ci.yml) runs it on
every push and PR to `main`.

## Workflow

1. Fork the repository.
2. Branch as `feature/<name>`.
3. Make the change, add a spec, update the affected pages under `docs/`.
4. Open a PR with a clear description of what changed and why.
