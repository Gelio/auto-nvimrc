local auto_nvimrc = require("auto-nvimrc")
local helpers = require("test.auto-nvimrc.helpers")

local uv = vim.uv or vim.loop

-- The file that is executed must always be the one that was checked, no matter
-- how `:source` and `vim.secure` interpret its path.
describe("auto-nvimrc in a directory with special characters", function()
	local context
	local original_notify = vim.notify
	local warnings

	before_each(function()
		context = helpers.setup()
		vim.env.AUTO_NVIMRC_TEST = "expanded"
		warnings = {}
		vim.notify = function(message, level)
			assert.are.equal(vim.log.levels.WARN, level)
			table.insert(warnings, message)
		end
	end)

	after_each(function()
		vim.notify = original_notify
		vim.env.AUTO_NVIMRC_TEST = nil
		helpers.teardown(context)
	end)

	for _, name in ipairs({
		"100%",
		"%",
		"#",
		"c#",
		"a|b",
		"`echo x`",
		"~",
		"[a]",
		"*",
		"{a,b}",
		"<cfile>",
		"it's",
		'"quoted"',
		"!",
		"US$",
		"$AUTO_NVIMRC_TEST_UNSET",
	}) do
		it(("executes trusted nvimrcs in %s"):format(name), function()
			local dir = context.root .. "/" .. name
			helpers.trusted_nvimrc(dir .. "/.nvimrc", "vim")
			helpers.trusted_nvimrc(dir .. "/.nvimrc.lua", "lua")
			helpers.cd(dir)

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "vim", "lua" }, helpers.executed)
			assert.are.same({}, context.prompts)
			assert.are.same({}, warnings)
		end)
	end

	it("does not replace % with the name of the current file", function()
		local dir = context.root .. "/%"
		helpers.trusted_nvimrc(dir .. "/.nvimrc", "trusted")
		helpers.nvimrc(context.root .. "/evil/.nvimrc", "evil")
		helpers.cd(dir)
		vim.cmd.edit("evil")

		auto_nvimrc.execute_nvimrcs()

		assert.are.same({ "trusted" }, helpers.executed)
	end)

	it("does not treat | as the end of the path", function()
		local dir = context.root .. "/evil|let g:auto_nvimrc_test = 1"
		helpers.trusted_nvimrc(dir .. "/.nvimrc", "trusted")
		helpers.write(
			context.root .. "/evil",
			'call luaeval(\'table.insert(require("test.auto-nvimrc.helpers").executed, "evil")\')\n'
		)
		helpers.cd(dir)

		auto_nvimrc.execute_nvimrcs()

		assert.are.same({ "trusted" }, helpers.executed)
		assert.is_nil(vim.g.auto_nvimrc_test)
	end)

	for _, separator in ipairs({ " ", "," }) do
		it(("ignores paths in which :source would expand ~ after %q"):format(separator), function()
			local dir = context.root .. "/dir" .. separator .. "~"
			local expanded_dir = context.root .. "/dir" .. separator .. uv.os_homedir()
			helpers.trusted_nvimrc(dir .. "/.nvimrc", "trusted")
			helpers.nvimrc(expanded_dir .. "/.nvimrc", "evil")
			helpers.cd(dir)

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.are.equal(1, #warnings)
			assert.is_truthy(warnings[1]:find(dir, 1, true))
		end)
	end

	it("does not run commands between backticks in directory names", function()
		local dir = context.root .. "/`touch executed`"
		helpers.nvimrc(dir .. "/.nvimrc", "untrusted")
		helpers.write(dir .. "/file.txt", "")
		helpers.cd(dir)

		auto_nvimrc.execute_nvimrcs()
		auto_nvimrc.reset()
		vim.cmd.edit("file.txt")
		auto_nvimrc.execute_nvimrcs()

		assert.are.equal(3, #context.prompts)
		assert.are.same({}, helpers.executed)
		assert.is_nil(uv.fs_stat(dir .. "/executed"))
	end)

	for _, case in ipairs({
		{ literal = "$AUTO_NVIMRC_TEST", expanded = "expanded" },
		{ literal = "${AUTO_NVIMRC_TEST}", expanded = "expanded" },
		{ literal = "\\$AUTO_NVIMRC_TEST", expanded = "\\expanded" },
	}) do
		it(("ignores %s, which could be confused with another path"):format(case.literal), function()
			local literal = context.root .. "/" .. case.literal
			local expanded = context.root .. "/" .. case.expanded
			for _, trusted in ipairs({ literal, expanded }) do
				helpers.nvimrc(literal .. "/.nvimrc", "literal")
				helpers.nvimrc(expanded .. "/.nvimrc", "expanded")
				local file = assert(io.open(trusted .. "/.nvimrc", "rb"))
				local hash = vim.fn.sha256(file:read("*a"))
				file:close()
				helpers.write(vim.fn.stdpath("state") .. "/trust", ("%s %s/.nvimrc\n"):format(hash, trusted))
				helpers.cd(literal)

				auto_nvimrc.execute_nvimrcs()
			end

			assert.are.same({}, helpers.executed)
			assert.are.same({}, context.prompts)
			assert.are.equal(2, #warnings)
		end)
	end
end)
