local M = {}

local uv = vim.uv or vim.loop

--- Whether `vim.secure` and `:source` both interpret the path literally.
---
--- Both expand some special sequences on their own, and not the same ones. For
--- such a path, the file that is checked could differ from the one that is
--- executed, so the user could be tricked into running code they did not trust.
---
---@param path string
---@return boolean
local function is_literal_path(path)
	-- `vim.secure` normalizes the path, which expands `$VAR`.
	local checked_path = uv.fs_realpath(vim.fs.normalize(path))
	if checked_path == nil or checked_path ~= uv.fs_realpath(path) then
		return false
	end

	-- `:source` also expands `${VAR}`, and `~` after a space or a comma.
	return not path:find("${", 1, true) and not path:find("[ ,]~")
end

---@param nvimrc_path string
local function maybe_execute_nvimrc(nvimrc_path)
	local file_content = vim.secure.read(nvimrc_path)

	if file_content == nil then
		-- The user did not trust the file. Ignoring
		return
	end

	-- With `magic`, characters like `%`, `#` and `|` would make this execute
	-- something else than the file that was just checked.
	vim.cmd.source({ args = { nvimrc_path }, magic = { file = false, bar = false } })
end

--- Finds files with the given name, starting in the directory of the current
--- file (or the current directory, if there is none) and going upwards.
---
--- `vim.fn.findfile` is not safe here. It expands special characters in the
--- names of the searched directories, and even runs commands between backticks.
---
---@param name string
---@return string[] paths absolute paths, the closest one first
local function find_upwards(name)
	local buffer_name = vim.api.nvim_buf_get_name(0)
	local is_file = buffer_name ~= "" and not buffer_name:find("^%a[%w+.-]*://")
	local dir = is_file and vim.fn.fnamemodify(buffer_name, ":h") or vim.fn.getcwd()

	---@type string[]
	local paths = {}
	while true do
		local path = dir:gsub("/$", "") .. "/" .. name
		local stat = uv.fs_stat(path)
		if stat and stat.type ~= "directory" then
			table.insert(paths, path)
		end

		local parent = vim.fn.fnamemodify(dir, ":h")
		if parent == dir then
			return paths
		end
		dir = parent
	end
end

---@return string[]
local function get_nvimrcs()
	local nvimrcs = vim.list_extend(find_upwards(".nvimrc"), find_upwards(".nvimrc.lua"))

	return vim.tbl_filter(function(nvimrc)
		if is_literal_path(nvimrc) then
			return true
		end

		vim.notify(
			("auto-nvimrc: ignoring %s, because its path contains special characters"):format(nvimrc),
			vim.log.levels.WARN
		)
		return false
	end, nvimrcs)
end

--- Resets the trust information about nvimrcs
--- and re-executes them.
function M.reset()
	local nvimrcs = get_nvimrcs()

	for _, nvimrc_path in ipairs(nvimrcs) do
		vim.secure.trust({
			action = "remove",
			path = nvimrc_path,
		})

		maybe_execute_nvimrc(nvimrc_path)
	end
end

function M.execute_nvimrcs()
	local nvimrcs = get_nvimrcs()

	for _, nvimrc_path in ipairs(nvimrcs) do
		maybe_execute_nvimrc(nvimrc_path)
	end
end

return M
