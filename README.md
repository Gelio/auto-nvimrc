# auto-nvimrc

> [!IMPORTANT]
>
> This plugin is archived and no longer maintained. Since version 0.12, Neovim
> does this on its own with `'exrc'`. Existing installs keep working.

Executes `.nvimrc` and `.nvimrc.lua` files from the current and parent
directories.

Prompts the user to trust the files before executing them.

## Moving to `'exrc'`

You need Neovim 0.12 or newer. In older versions, `'exrc'` only looks in the
current directory.

1. Remove this plugin, so that `.nvimrc` files are not executed twice.

2. Add this to your `init.lua`:

   ```lua
   vim.o.exrc = true
   ```

3. Rename `.nvimrc.lua` files to `.nvim.lua`. `.nvimrc` files work as they are
   and stay trusted.

4. If a renamed file uses `<sfile>` to find its own directory, replace it.
   `'exrc'` does not set it in Lua files:

   ```diff
   -local dir = vim.fn.expand("<sfile>:p:h")
   +local dir = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
   ```

5. Start Neovim in each project with a renamed file, choose **view** at the
   prompt, run `:trust`, and restart Neovim.

What works differently:

- The search starts in the directory Neovim was started in, not in the directory
  of the current file. `nvim ~/project/file` started elsewhere does not load
  `~/project/.nvim.lua`.
- The files are executed once, after your `init.lua`. To execute them again,
  restart Neovim.
- Instead of `reset()`, run `:trust ++remove <file>`.

See `:help 'exrc'` and `:help :trust`.

## Requirements

Neovim 0.9 or newer

## Setup

[lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
    "Gelio/auto-nvimrc",
    config = function()
        local auto_nvimrc = require("auto-nvimrc")
        auto_nvimrc.execute_nvimrcs()

        vim.api.nvim_create_user_command("AutoNvimrcReset", function()
            auto_nvimrc.reset()
        end, {})
    end,
}
```

The plugin does not do anything until one of its functions is called.

## API

- `require("auto-nvimrc").execute_nvimrcs()`

  Finds the files and executes the trusted ones. Prompts for each file that is
  not trusted yet, or that changed since it was trusted.

  The search starts in the directory of the current file, or in the current
  directory if no file is open. All `.nvimrc` files are executed first, followed
  by all `.nvimrc.lua` files. Within each group, the closest file goes first, so
  files from parent directories can override its settings.

- `require("auto-nvimrc").reset()`

  Forgets whether the files found from the current location are trusted or
  denied, and prompts for each of them again.

## Trusting files

Trusted files can run any code, so review them first. The prompt comes from
Neovim's `vim.secure.read()`:

- **ignore** skips the file this time.
- **view** opens the file without executing it. Run `:trust` in it to trust it,
  then call `execute_nvimrcs()` again or restart Neovim.
- **deny** skips the file from now on, until `reset()` or `:trust ++remove`.
- **allow** trusts and executes the file. Neovim 0.12 removed this option, so
  use **view** and `:trust` there.

Trust applies to the exact content of a file. After any change, you are asked
again. See `:help :trust` for managing trusted files.

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md).
