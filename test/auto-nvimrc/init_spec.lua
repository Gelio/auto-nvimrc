local auto_nvimrc = require("auto-nvimrc")
local helpers = require("test.auto-nvimrc.helpers")

local choice = helpers.choice

describe("auto-nvimrc", function()
	local context
	local project

	before_each(function()
		context = helpers.setup()
		project = context.root .. "/parent/project"
		vim.fn.mkdir(project, "p")
		helpers.cd(project)
	end)

	after_each(function()
		helpers.teardown(context)
	end)

	describe("execute_nvimrcs", function()
		it("does nothing when there are no nvimrcs", function()
			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.are.same({}, context.prompts)
		end)

		it("executes trusted Vimscript and Lua files without prompting", function()
			helpers.trusted_nvimrc(project .. "/.nvimrc", "vim")
			helpers.trusted_nvimrc(project .. "/.nvimrc.lua", "lua")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "vim", "lua" }, helpers.executed)
			assert.are.same({}, context.prompts)
		end)

		it("executes every .nvimrc before any .nvimrc.lua, the closest directory first", function()
			for name, dir in pairs({ project = project, parent = context.root .. "/parent", root = context.root }) do
				helpers.trusted_nvimrc(dir .. "/.nvimrc", name .. " vim")
				helpers.trusted_nvimrc(dir .. "/.nvimrc.lua", name .. " lua")
			end

			auto_nvimrc.execute_nvimrcs()

			assert.are.same(
				{ "project vim", "parent vim", "root vim", "project lua", "parent lua", "root lua" },
				helpers.executed
			)
		end)

		it("ignores nvimrcs in child and sibling directories", function()
			helpers.trusted_nvimrc(project .. "/child/.nvimrc.lua", "child")
			helpers.trusted_nvimrc(context.root .. "/parent/sibling/.nvimrc.lua", "sibling")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.are.same({}, context.prompts)
		end)

		it("ignores directories named like nvimrcs", function()
			vim.fn.mkdir(project .. "/.nvimrc", "p")
			vim.fn.mkdir(project .. "/.nvimrc.lua", "p")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, context.prompts)
		end)

		it("searches from the directory of the current file, when there is one", function()
			local other = context.root .. "/other"
			helpers.trusted_nvimrc(project .. "/.nvimrc.lua", "cwd")
			helpers.trusted_nvimrc(other .. "/.nvimrc.lua", "current file")
			vim.cmd.edit(other .. "/file.txt")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "current file" }, helpers.executed)
		end)

		it("searches from the current directory when the buffer is not a file", function()
			helpers.trusted_nvimrc(project .. "/.nvimrc.lua", "cwd")
			vim.api.nvim_buf_set_name(0, "custom://some/buffer")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "cwd" }, helpers.executed)
		end)

		it("executes a file once regardless of 'suffixesadd'", function()
			helpers.trusted_nvimrc(project .. "/.nvimrc.lua", "lua")
			vim.bo.suffixesadd = ".lua"

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "lua" }, helpers.executed)
		end)

		it("supports spaces in the path", function()
			local dir = context.root .. "/with some spaces"
			helpers.trusted_nvimrc(dir .. "/.nvimrc", "vim")
			helpers.trusted_nvimrc(dir .. "/.nvimrc.lua", "lua")
			helpers.cd(dir)

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "vim", "lua" }, helpers.executed)
		end)

		it("propagates errors and stops at the failing file", function()
			helpers.write(project .. "/.nvimrc.lua", "error('broken nvimrc')\n")
			helpers.trust(project .. "/.nvimrc.lua")
			helpers.trusted_nvimrc(context.root .. "/.nvimrc.lua", "root")

			local ok, err = pcall(auto_nvimrc.execute_nvimrcs)

			assert.is_false(ok)
			assert.is_truthy(tostring(err):find("broken nvimrc", 1, true))
			assert.are.same({}, helpers.executed)
		end)
	end)

	describe("trust", function()
		local nvimrc

		before_each(function()
			nvimrc = project .. "/.nvimrc.lua"
		end)

		it("prompts once for each unknown file and names it", function()
			helpers.nvimrc(project .. "/.nvimrc", "vim")
			helpers.nvimrc(nvimrc, "lua")

			auto_nvimrc.execute_nvimrcs()

			assert.are.equal(2, #context.prompts)
			assert.is_truthy(context.prompts[1]:find(project .. "/.nvimrc", 1, true))
			assert.is_nil(context.prompts[1]:find(".nvimrc.lua", 1, true))
			assert.is_truthy(context.prompts[2]:find(project .. "/.nvimrc.lua", 1, true))
			assert.are.same({}, helpers.executed)
		end)

		for _, answer in ipairs({ "dismiss", "ignore", "view" }) do
			it(("does not execute or remember the file after choosing to %s"):format(answer), function()
				helpers.nvimrc(nvimrc, "lua")
				context.answer = choice[answer]

				auto_nvimrc.execute_nvimrcs()
				assert.are.same({}, helpers.executed)
				assert.is_nil(helpers.trust_entry(nvimrc))

				auto_nvimrc.execute_nvimrcs()
				assert.are.same({}, helpers.executed)
				assert.are.equal(2, #context.prompts)
			end)
		end

		it("does not execute the file when the prompt is interrupted", function()
			helpers.nvimrc(nvimrc, "lua")
			vim.fn.confirm = function()
				error("Keyboard interrupt", 0)
			end

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.is_nil(helpers.trust_entry(nvimrc))
		end)

		it("does not execute a denied file and does not prompt for it again", function()
			helpers.nvimrc(nvimrc, "lua")
			context.answer = choice.deny

			auto_nvimrc.execute_nvimrcs()
			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.are.equal(1, #context.prompts)
			assert.are.equal("!", helpers.trust_entry(nvimrc))
		end)

		it("executes a file that was viewed and then trusted with :trust", function()
			helpers.nvimrc(nvimrc, "lua")
			context.answer = choice.view

			auto_nvimrc.execute_nvimrcs()
			assert.are.equal(nvimrc, vim.api.nvim_buf_get_name(0))
			assert.are.same({}, helpers.executed)

			vim.cmd("silent trust")
			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "lua" }, helpers.executed)
			assert.are.equal(1, #context.prompts)
		end)

		if vim.fn.has("nvim-0.12") == 0 then
			it("executes and remembers the file after choosing to allow", function()
				helpers.nvimrc(nvimrc, "lua")
				context.answer = choice.allow

				auto_nvimrc.execute_nvimrcs()
				auto_nvimrc.execute_nvimrcs()

				assert.are.same({ "lua", "lua" }, helpers.executed)
				assert.are.equal(1, #context.prompts)
			end)
		end

		it("does not execute a file that changed after it was trusted", function()
			helpers.trusted_nvimrc(nvimrc, "original")
			helpers.nvimrc(nvimrc, "tampered")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.are.equal(1, #context.prompts)
		end)

		it("does not extend trust to a file with the same content elsewhere", function()
			helpers.trusted_nvimrc(context.root .. "/other/.nvimrc.lua", "same")
			helpers.nvimrc(nvimrc, "same")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({}, helpers.executed)
			assert.are.equal(1, #context.prompts)
		end)

		it("does not extend trust to nvimrcs in other directories", function()
			helpers.nvimrc(context.root .. "/parent/.nvimrc.lua", "untrusted parent")
			helpers.trusted_nvimrc(context.root .. "/.nvimrc.lua", "trusted root")
			helpers.trusted_nvimrc(nvimrc, "trusted project")

			auto_nvimrc.execute_nvimrcs()

			assert.are.same({ "trusted project", "trusted root" }, helpers.executed)
			assert.are.equal(1, #context.prompts)
		end)

		it("applies to the target of a symlink", function()
			local uv = vim.uv or vim.loop
			local trusted_target = context.root .. "/targets/trusted.lua"
			local untrusted_target = context.root .. "/targets/untrusted.lua"
			helpers.trusted_nvimrc(trusted_target, "trusted")
			helpers.nvimrc(untrusted_target, "untrusted")

			assert(uv.fs_symlink(trusted_target, nvimrc))
			auto_nvimrc.execute_nvimrcs()
			assert.are.same({ "trusted" }, helpers.executed)

			assert(uv.fs_unlink(nvimrc))
			assert(uv.fs_symlink(untrusted_target, nvimrc))
			auto_nvimrc.execute_nvimrcs()
			assert.are.same({ "trusted" }, helpers.executed)
			assert.are.equal(1, #context.prompts)
		end)
	end)

	describe("reset", function()
		it("does nothing when there are no nvimrcs", function()
			auto_nvimrc.reset()

			assert.are.same({}, helpers.executed)
			assert.are.same({}, context.prompts)
		end)

		it("forgets trusted files and prompts for them again", function()
			local paths = { project .. "/.nvimrc", project .. "/.nvimrc.lua", context.root .. "/.nvimrc.lua" }
			for _, path in ipairs(paths) do
				helpers.trusted_nvimrc(path, path)
			end

			auto_nvimrc.reset()

			assert.are.same({}, helpers.executed)
			assert.are.equal(#paths, #context.prompts)
			for _, path in ipairs(paths) do
				assert.is_nil(helpers.trust_entry(path))
			end
		end)

		it("prompts again for denied files", function()
			local nvimrc = project .. "/.nvimrc.lua"
			helpers.nvimrc(nvimrc, "lua")
			assert(vim.secure.trust({ action = "deny", path = nvimrc }))

			auto_nvimrc.reset()

			assert.are.same({}, helpers.executed)
			assert.are.equal(1, #context.prompts)
			assert.is_nil(helpers.trust_entry(nvimrc))
		end)

		it("keeps the trust information of unrelated files", function()
			local unrelated = context.root .. "/unrelated/.nvimrc.lua"
			helpers.trusted_nvimrc(unrelated, "unrelated")
			helpers.trusted_nvimrc(project .. "/.nvimrc.lua", "project")
			local entry = helpers.trust_entry(unrelated)

			auto_nvimrc.reset()

			assert.is_truthy(entry)
			assert.are.equal(entry, helpers.trust_entry(unrelated))
		end)
	end)
end)
