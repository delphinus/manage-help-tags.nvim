-- Luacheck configuration for manage-help-tags.nvim
-- Docs: https://luacheck.readthedocs.io/en/stable/config.html

-- Neovim embeds LuaJIT.
std = "luajit"
cache = true

read_globals = { "vim" }

globals = { "vim.o" }

-- Line width is owned by StyLua (column_width in .stylua.toml).
ignore = { "631" }
