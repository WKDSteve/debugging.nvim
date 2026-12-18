-- The hand line of debugging.messages-capture ("once in the real editor: <c, then paste in another program shows the
-- messages") with the REAL system clipboard (`clipboard = "real"`: Windows, never on CI; the run keeps what the clipboard
-- held and puts it back). The child has the machine's clipboard for its `+` register: <c writes `:messages` to it
-- through lib.nvim, and the step reads it back as another program would paste it.
return {
  id = "debugging.messages-capture-real",
  task = "debugging.nvim/abnahme-zwischenablage-startup-benchmark-und-proc-watch-von",
  title = "debugging.nvim: <c puts the messages on the real clipboard, where another program pastes them",
  engine = "rpc",
  clipboard = "real",
  sizes = { { rows = 20, cols = 120 } },
  steps = {
    {
      lua = [[vim.opt.shortmess:append("I")
      vim.o.swapfile = false
      require("debugging").setup({})
      vim.cmd('echomsg "build finished: 3 warnings"')]],
      note = "the real setup, a message to capture",
    },
    { copy = "before", note = "another program copied something first" },
    { keys = "<c", note = "the capture key" },
    {
      clipboard = "text",
      match = "build finished: 3 warnings",
      timeout = 15000,
      note = "pasted in another program: the messages are there",
    },
  },
}
