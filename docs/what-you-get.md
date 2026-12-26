# What You Get With the Defaults

`opts = {}` enables every category except the opt-in `neotree`. The ones
worth knowing on day one:

| Command | Does |
| --- | --- |
| `:Debug` | Overview of the categories your setup has enabled |
| `:Debug messages show` | A popup of the recent messages (`<lt>m`; `<lt>e` for errors only), live with ui.nvim |
| `:Debug messages capture` | The `:messages` history to a file and the clipboard |
| `:Debug autocmds runtime BufEnter *` | The live registry, for one event and pattern |
| `:Debug autocmds all` | Registry versus what the source claims to register, plus the diff |
| `:Debug report buf` | A table of the listed buffers: number, filetype, modified flag, name |
| `:Debug dump my_global` | A recursive dump of a Lua value, or the word under the cursor |
| `:Debug proc start 200` | Log `system()`/`jobstart` call durations, with a traceback from 200 ms |
| `:Debug module reload` | Reload the current buffer's Lua module without restarting |
| `:Debug health` | `:checkhealth debugging` |

The full two-level surface is [commands.md](commands.md); every key is in the [bindings cheatsheet](BINDINGS.md).
