local uv = vim.uv or vim.loop

local M = {}

--- Return values of `vim.fn.confirm` in the prompt shown by `vim.secure.read`.
M.choice = {
	dismiss = 0,
	ignore = 1,
	view = 2,
	deny = 3,
	--- Not offered for files since Neovim 0.12
	allow = 4,
}

--- Labels of the nvimrcs created by `M.nvimrc` that were executed, in order.
---@type string[]
M.executed = {}

local original_confirm = vim.fn.confirm
local original_cwd = uv.cwd()

local function trust_db_path()
	return vim.fn.stdpath("state") .. "/trust"
end

--- Creates an empty project directory and an empty trust database, and starts
--- recording prompts and executed nvimrcs.
---
---@return table context
function M.setup()
	local state_dir = vim.fn.stdpath("state")
	assert(state_dir:find("/.tests/state", 1, true), "refusing to use the real trust database: " .. state_dir)
	vim.fn.mkdir(state_dir, "p")
	vim.fn.delete(trust_db_path())

	local root = vim.fn.tempname()
	vim.fn.mkdir(root, "p")

	local context = {
		root = uv.fs_realpath(root),
		--- Messages of the trust prompts shown so far
		prompts = {},
		--- What the prompt returns
		answer = M.choice.ignore,
	}

	M.executed = {}

	vim.fn.confirm = function(message)
		table.insert(context.prompts, message)
		return context.answer
	end

	return context
end

---@param context table
function M.teardown(context)
	vim.fn.confirm = original_confirm
	vim.cmd("silent! %bwipeout!")
	uv.chdir(original_cwd)
	vim.fn.delete(context.root, "rf")
	vim.fn.delete(trust_db_path())
	M.executed = {}
end

---@param path string
---@param content string
function M.write(path, content)
	vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
	local file = assert(io.open(path, "wb"))
	file:write(content)
	file:close()
end

--- Content of an nvimrc that records its execution. It is only valid in the
--- language that matches the extension of `path`.
---
---@param path string
---@param label string
function M.nvimrc(path, label)
	local content
	if path:match("%.lua$") then
		content = ([[
local label = %q
table.insert(require("test.auto-nvimrc.helpers").executed, label)
]]):format(label)
	else
		content = ([[
let s:label = '%s'
call luaeval('table.insert(require("test.auto-nvimrc.helpers").executed, _A)', s:label)
]]):format(label)
	end
	M.write(path, content)
end

--- Trusts the current content of the file, like running `:trust` in its buffer.
---
---@param path string
function M.trust(path)
	-- Neovim < 0.12 only allows files by their buffer number
	local bufnr = vim.fn.bufadd(path)
	vim.fn.bufload(bufnr)
	assert(vim.secure.trust({ action = "allow", bufnr = bufnr }))
	vim.api.nvim_buf_delete(bufnr, { force = true })
end

--- Creates an nvimrc that is already trusted.
---
---@param path string
---@param label string
function M.trusted_nvimrc(path, label)
	M.nvimrc(path, label)
	M.trust(path)
end

--- Returns the entry of the file in the trust database: the hash of the
--- trusted content, "!" for denied files, and nil for unknown ones.
---
---@param path string
---@return string?
function M.trust_entry(path)
	if vim.fn.filereadable(trust_db_path()) == 0 then
		return nil
	end
	for _, line in ipairs(vim.fn.readfile(trust_db_path())) do
		local hash, file = line:match("^(%S+) (.+)$")
		if file == path then
			return hash
		end
	end
end

--- Changes the current directory without interpreting special characters.
---
---@param path string
function M.cd(path)
	assert(uv.chdir(path))
end

return M
