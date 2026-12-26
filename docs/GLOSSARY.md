# Glossary

The words this repository uses, explained as far as they matter here. It is not
a manual: each entry says what the term means in debugging.nvim and where to
read more. How to use the commands is in [commands.md](commands.md).

- [Terms of this plugin](#terms-of-this-plugin)
- [Messages](#messages)
- [Neovim](#neovim)
- [Tools and libraries](#tools-and-libraries)

## Terms of this plugin

| Term | Meaning here | More |
| --- | --- | --- |
| **Category, action** | The two levels of `:Debug {category} {action}`, for example `report buf`. | [commands.md](commands.md#categories-at-a-glance) |
| **Feature flag** (`features.*`) | Switches a category on or off. A category that is off does not appear in `:Debug <Tab>`; `neotree` is off by default, `all = true` turns everything on. | [CORE.md](FEATURES/CORE.md#per-category-feature-flags-with-an-all--true-shorthand) |
| **Overview** | What `:Debug` without arguments shows: the enabled categories and their actions, in a float or a notification (option `overview`). | [CORE.md](FEATURES/CORE.md#overview-as-a-scrollable-float) |
| **Report / inspect** | `report` prints a snapshot of the listed buffers, the tabs or the windows; `inspect` shows the scoped options and state of one buffer, window or tab page. | [TOOLS.md](FEATURES/TOOLS.md) |
| **Runtime, sources, all** | Three views of autocommands: registered right now, found in the source tree (static scan), and both compared. | [AUTOCMDS.md](FEATURES/AUTOCMDS.md) |
| **Tracer** (`proc start`) | Wraps Neovim's `system`, `vim.system` and `jobstart` calls and logs their duration, with a Lua traceback for slow ones. It does not see processes started any other way. | [PROC.md](FEATURES/PROC.md#in-process-tracer-proc-startstopstatuslog) |
| **Watcher** (`proc watch`) | A bundled PowerShell script that lists, from outside, the processes below any running `nvim`. Windows only. | [PROC.md](FEATURES/PROC.md#external-process-tree-watcher-proc-watch-windows) |
| **Keylogger** | `:Debug keylogger` records the keys pressed in one terminal buffer, passwords typed there included. | [TOOLS.md](FEATURES/TOOLS.md#terminal-keylogger) |
| **Module reload** | Unloads and requires again the Lua module of the current buffer, only that one. | [TOOLS.md](FEATURES/TOOLS.md#module-reload) |
| **Startup benchmark** | Starts a separate headless Neovim with `--startuptime` and reports the total and the slowest scripts. | [TOOLS.md](FEATURES/TOOLS.md#startup-benchmark) |
| **Neo-tree safety bridge** | Opt-in actions that call a watcher and safety module from your own config; debugging.nvim does not ship these modules. | [TOOLS.md](FEATURES/TOOLS.md#neo-tree-safety-bridge-opt-in) |
| **Quarantine** | Two things: under `neotree`, the state of that watcher module; under `filetree`, the folders filetree.nvim holds back after an event storm. | [TOOLS.md](FEATURES/TOOLS.md#the-file-layer-of-filetreenvims-own-tree) |
| **neotest adapter** | The plugin that tells neotest how to find tests. `:Debug neotest` compares the configured ones with the registered ones. | [TOOLS.md](FEATURES/TOOLS.md#neotest-diagnostics) |

## Messages

| Term | Meaning here | More |
| --- | --- | --- |
| **Recent-messages popup** | One popup over the messages Neovim showed recently, filtered to all, non-error or errors. Live with ui.nvim, a static snapshot without. | [VIEWS.md](FEATURES/VIEWS.md#recent-messages-popup) |
| **Message store** | The list in `lib.nvim.messages` the popup reads. Notifications sent through lib.nvim are always in it; other messages only while its logger is attached. | [installation.md](installation.md#what-feeds-the-recent-messages-popup) |
| **`noice` category** | A kept name for `noice all` and `noice errors`, which open the popup. Noice itself is not needed for it. | [VIEWS.md](FEATURES/VIEWS.md#recent-messages-popup) |
| **Capture** | Writing the current `:messages` output to a timestamped file, the clipboard or both. | [VIEWS.md](FEATURES/VIEWS.md#capture-to-file-to-clipboard-or-both) |

## Neovim

| Term | Meaning here | More |
| --- | --- | --- |
| **`<lt>`** | The literal `<` key, the default prefix of the view keymaps. | [BINDINGS.md](BINDINGS.md#default-keymaps) |
| **Health check** | `:checkhealth debugging` (or `:Debug health`): reports per feature what is missing. | [CORE.md](FEATURES/CORE.md#checkhealth-debugging) |
| **Tree-sitter** | Parser used by the `autocmds sources` scan; without the Lua parser a simpler text scan is used. | [AUTOCMDS.md](FEATURES/AUTOCMDS.md#tree-sitter-parser-with-a-text-fallback) |

## Tools and libraries

| Term | Meaning here | More |
| --- | --- | --- |
| **lib.nvim** | Shared base of the plugins of this family: command layer, notifications, file writes, progress. | [lib.nvim](https://github.com/WKDSteve/lib.nvim) |
| **ui.nvim** | Optional here: its `ui.kit.message_log` makes the recent-messages popup live and paginated. | [ui.nvim](https://github.com/WKDSteve/ui.nvim) |
| **testing.nvim** | Test runner of this family; runs the specs headless. | [testing.nvim](https://github.com/WKDSteve/testing.nvim) |
