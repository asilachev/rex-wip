std = "lua51"
read_globals = { "rex" }
max_line_length = 140
ignore = { "431" } -- a local named like a module, such as text
files["init.example.lua"] = { globals = { "package" } }
files["test"] = { globals = { "rex", "unpack", "table.unpack" } }
exclude_files = { ".claude" } -- agents' worktrees
