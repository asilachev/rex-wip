#!/bin/sh
# Everything CI runs. Needs luacheck, shellcheck and Lua 5.1 or later; stylua is optional.
set -eu
cd "$(dirname "$0")/.."
luacheck --quiet .
shellcheck wip/*.sh scripts/*.sh
if command -v stylua >/dev/null; then stylua --check .; fi
"${LUA:-lua}" test/run.lua
