-- TESTS/guard_allow_spec.lua
-- `.testing.lua` allows what a sheet with `clipboard = "real"` writes outside the sandbox: testing.sheet keeps what
-- the clipboard held below the user's state directory until it is back. That sheet runs only without CI=true, where
-- the fs guard turned the suite red for it. Nothing here touches the clipboard or writes a file.

return function(H)
  local clipboard = require("testing.sheet.clipboard")
  if type(clipboard.keep_home) ~= "function" then
    print("n/a  this testing.nvim keeps the saved clipboard in the temp directory")
    return
  end

  -- The folder of the probe does not exist, so the open fails; the fs guard judges the path all the same, and fails
  -- this file when `guard_allow.fs` does not name the folder.
  local fd = io.open(clipboard.keep_home() .. "/guard-allow-probe/never-written", "w")
  if fd then
    fd:close()
  end
  H.eq(fd, nil, "guard_allow: the probe writes nothing")
end
