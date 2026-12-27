-- TESTS/literal_walk_spec.lua — the neotest framework report: a folder called `$NAME` while that
-- variable is set is walked itself, not the folder the variable leads to. With a lib.nvim that has no
-- `fs.literal.dir` the walk still works.

return function(H)
  local eq = H.eq

  local function put(path, lines)
    vim.fn.mkdir(vim.fs.dirname(path, { expand_env = false }), "p")
    vim.fn.writefile(lines, path)
  end

  local neotest = require("debugging.actions.neotest")
  local config = require("debugging.config")
  local MARKER =
    { literal = "jest.config.js", decoy = "vitest.config.ts", plain = "vitest.config.js" }

  local function seed(folder, side)
    put(folder .. "/" .. MARKER[side], { "x" })
  end

  local function walk(folder)
    assert(vim.uv.chdir(folder))
    local options = config.get().neotest
    local output, markers, notify = options.output, options.markers, vim.notify
    options.output = "notify"
    options.markers = { MARKER.literal, MARKER.decoy, MARKER.plain }
    vim.notify = function() end
    local ok, lines = pcall(neotest.framework)
    options.output, options.markers, vim.notify = output, markers, notify
    assert(ok, tostring(lines))
    local got = {}
    for _, line in ipairs(lines) do
      got[#got + 1] = line:match("^  %+ (.+)$")
    end
    return table.concat(got, ",")
  end

  local expected = MARKER.literal
  local plain_expected = MARKER.plain

  local base = vim.fs.normalize(vim.fn.tempname(), { expand_env = false })
  local literal_dir, decoy, plain = base .. "/$LITWALK_SPEC", base .. "/decoy", base .. "/plain"
  local env, cwd = vim.env.LITWALK_SPEC, vim.uv.cwd()
  local MODULE = "lib.nvim.fs.literal"
  local loaded, preload = package.loaded[MODULE], package.preload[MODULE]
  vim.env.LITWALK_SPEC = "decoy"

  local ok, err = pcall(function()
    seed(literal_dir, "literal")
    seed(decoy, "decoy")
    seed(plain, "plain")
    eq(walk(literal_dir), expected, "a folder named $NAME is walked literally")

    -- a lib.nvim from before `dir`
    local older = vim.tbl_extend("force", {}, require(MODULE))
    older.dir = nil
    package.loaded[MODULE] = older
    eq(walk(plain), plain_expected, "an older lib.nvim: vim.fs.dir")

    -- no such module at all
    package.loaded[MODULE] = nil
    package.preload[MODULE] = function()
      error("module '" .. MODULE .. "' not found")
    end
    eq(walk(plain), plain_expected, "no lib.nvim.fs.literal: vim.fs.dir")
  end)

  package.loaded[MODULE], package.preload[MODULE] = loaded, preload
  vim.env.LITWALK_SPEC = env
  assert(vim.uv.chdir(cwd))
  vim.fn.delete(base, "rf")
  assert(ok, tostring(err))
end
