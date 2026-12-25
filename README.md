# manage-help-tags.nvim

[日本語版はこちら / Japanese version](README.ja.md)

Open help pages of lazy-loaded plugins without loading them.

## The problem

`:help` only searches `'runtimepath'`. A plugin that [lazy.nvim](https://github.com/folke/lazy.nvim) has not loaded yet is not in it, so its help is not found:

```
E661: No 'en' help for some-plugin
```

`:Telescope help_tags` lists the tags of such plugins, but selecting one runs `:help` and fails in the same way ([telescope.nvim#3726](https://github.com/nvim-telescope/telescope.nvim/issues/3726)).

## How it works

1. The tags files (`doc/tags`, `doc/tags-ja`, …) of all plugins are merged into one directory, `stdpath("config")/after/doc` by default. There is one merged file per language.
2. File names in the merged tags are absolute paths, so `:help` can open a page wherever the plugin is. The plugin itself stays unloaded.
3. The merged tags are regenerated when lazy.nvim installs, updates, restores or cleans plugins.

## Requirements

- Neovim >= 0.11
- [lazy.nvim](https://github.com/folke/lazy.nvim) (optional, see [Without lazy.nvim](#without-lazynvim))
- [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) (optional)

## Installation

```lua
{ "delphinus/manage-help-tags.nvim", lazy = false, opts = {} }
```

`lazy = false` is needed for the plugin to notice changes made by lazy.nvim.

The tags are generated the next time lazy.nvim changes plugins. To generate them right after the installation, restart Neovim and run this once:

```vim
:lua require("manage-help-tags").generate_tags()
```

If you keep your configuration in Git, ignore the generated files:

```gitignore
/after/doc/tags*
```

> [!WARNING]
> `tags` and `tags-??` in the directory are overwritten. If you have your own help files in `after/doc`, set `dir` to another directory.

## Options

These are the defaults:

```lua
{
  -- Regenerate the merged tags when lazy.nvim changes plugins.
  auto_generate = true,
  -- Where to store the merged tags. The last component must be "doc".
  -- Its parent is added to 'runtimepath' if it is not there.
  dir = vim.fs.joinpath(vim.fn.stdpath "config", "after", "doc"),
}
```

## Usage

`:help` works as usual.

For telescope.nvim, use `telescope()` instead of `builtin.help_tags`. The plain picker can open the pages too, but it cannot preview them, because it does not expect absolute paths in tags files.

```lua
local mht = require "manage-help-tags"
vim.keymap.set("n", "<Leader>fh", mht.telescope(), { desc = "Help tags" })
vim.keymap.set("n", "<Leader>fH", mht.telescope { lang = "en" }, { desc = "Help tags (English)" })
```

The argument is passed to `builtin.help_tags`.

## Without lazy.nvim

Pass the plugin directories yourself:

```lua
require("manage-help-tags").generate_tags { "/path/to/foo.nvim", "/path/to/bar.nvim" }
```

## License

MIT
