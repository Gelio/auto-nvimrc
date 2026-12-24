# Contributing to auto-nvimrc

Contributions are welcome!

For small changes, feel free to open a Pull Request right away.

For larger changes, please open an Issue first in the interest of both our time.
By discussing the feature/change request beforehand, we will spend less time in
a back-and-forth discussion in a Pull Request, and likely there will be fewer
necessary changes.

In either case, make sure to follow these guidelines:

1. Make sure [the tests](#tests) pass, and add new ones for the functionalities
   you add.

   This plugin executes code from project directories. Changes to how files are
   found, trusted or executed always need tests.

2. Use [StyLua](https://github.com/JohnnyMorganz/StyLua) for formatting and
   [selene](https://github.com/Kampfkarren/selene) for linting Lua code. Run
   both with `make lint`.
3. Follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/)
   commit message format.

## Tests

Tests are run using
[plenary.nvim's test harness](https://github.com/nvim-lua/plenary.nvim#plenarytest_harness).
See
[their testing guide](https://github.com/nvim-lua/plenary.nvim/blob/master/TESTS_README.md)
for more information about the APIs available in tests.

Run them with:

```sh
make test
```

The first run downloads plenary.nvim to `.tests/`. The tests also keep their
trust database there, so they do not affect the files you trust. Remove the
directory with `make test_clean`.
