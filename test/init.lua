-- Minimal init file for tests. Inspired by
-- https://github.com/folke/lazy.nvim/blob/main/tests/init.lua

local PLENARY_COMMIT = "74b06c6c75e4eeb3108ec01852001636d85a932b"

local uv = vim.uv or vim.loop

local init_path = debug.getinfo(1, "S").source:sub(2)
local root = uv.fs_realpath(vim.fn.fnamemodify(init_path, ":p:h:h"))

local function install_plenary()
	local path = root .. "/.tests/site/pack/deps/start/plenary.nvim"
	if uv.fs_stat(path .. "/plugin/plenary.vim") then
		return
	end

	print("Installing plenary.nvim\n")
	vim.fn.mkdir(path, "p")
	for _, args in ipairs({
		{ "init", "--quiet" },
		{ "fetch", "--quiet", "--depth=1", "https://github.com/nvim-lua/plenary.nvim.git", PLENARY_COMMIT },
		{ "checkout", "--quiet", "FETCH_HEAD" },
	}) do
		local output = vim.fn.system(vim.list_extend({ "git", "-C", path }, args))
		if vim.v.shell_error ~= 0 then
			print("Failed to install plenary.nvim: " .. output .. "\n")
			vim.cmd("cquit 1")
		end
	end
end

-- Keep the tests away from the user's real files. This matters most for
-- XDG_STATE_HOME, which is where the trust database lives.
vim.env.XDG_CONFIG_HOME = root .. "/.tests/config"
vim.env.XDG_DATA_HOME = root .. "/.tests/data"
vim.env.XDG_STATE_HOME = root .. "/.tests/state"
vim.env.XDG_CACHE_HOME = root .. "/.tests/cache"

-- Filetype plugins are irrelevant here, and the one for Lua needs a tree-sitter
-- parser that is not on the runtimepath below.
vim.cmd("filetype plugin indent off")
vim.opt.swapfile = false
vim.opt.shadafile = "NONE"
vim.opt.runtimepath = { root, vim.env.VIMRUNTIME }
vim.opt.packpath = { root .. "/.tests/site", vim.env.VIMRUNTIME }
install_plenary()
