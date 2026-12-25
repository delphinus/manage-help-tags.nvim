# manage-help-tags.nvim

[English version / 英語版はこちら](README.md)

遅延読み込みのプラグインのヘルプを、プラグインを読み込まずに開けるようにします。

## 解決したいこと

`:help` は `'runtimepath'` の中しか探しません。[lazy.nvim](https://github.com/folke/lazy.nvim) がまだ読み込んでいないプラグインはそこに入っていないので、ヘルプが見つかりません。

```
E661: No 'en' help for some-plugin
```

`:Telescope help_tags` の一覧にはこうしたプラグインのタグも出ますが、選ぶと `:help` を実行するので、同じように失敗します ([telescope.nvim#3726](https://github.com/nvim-telescope/telescope.nvim/issues/3726))。

## 仕組み

1. 全プラグインのタグファイル (`doc/tags`・`doc/tags-ja` など) を 1 つのディレクトリにまとめます。既定は `stdpath("config")/after/doc` で、言語ごとに 1 ファイルになります。
2. まとめたタグには、ヘルプのファイル名を絶対パスで書きます。プラグインがどこにあっても `:help` で開け、プラグインは読み込まれません。
3. lazy.nvim がプラグインをインストール・更新・復元・削除するたびに、タグを作り直します。

## 必要なもの

- Neovim 0.11 以降
- [lazy.nvim](https://github.com/folke/lazy.nvim) (任意。[lazy.nvim を使わない場合](#lazynvim-を使わない場合)を参照)
- [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) (任意)

## インストール

```lua
{ "delphinus/manage-help-tags.nvim", lazy = false, opts = {} }
```

lazy.nvim による変更に気付けるよう、`lazy = false` を付けてください。

タグは、次に lazy.nvim がプラグインを変更したときに作られます。インストールしてすぐに作るには、Neovim を再起動してから次を 1 回実行します。

```vim
:lua require("manage-help-tags").generate_tags()
```

設定を Git で管理しているなら、生成されるファイルを除外しておきます。

```gitignore
/after/doc/tags*
```

> [!WARNING]
> このディレクトリの `tags` と `tags-??` は上書きされます。自分で書いたヘルプを `after/doc` に置いている場合は、`dir` に別のディレクトリを指定してください。

## オプション

既定値は次のとおりです。

```lua
{
  -- lazy.nvim がプラグインを変更したときにタグを作り直す
  auto_generate = true,
  -- まとめたタグの置き場所。末尾は "doc" にする
  -- 親ディレクトリが 'runtimepath' に無ければ追加する
  dir = vim.fs.joinpath(vim.fn.stdpath "config", "after", "doc"),
}
```

## 使い方

`:help` はいつもどおり使えます。

telescope.nvim では、`builtin.help_tags` の代わりに `telescope()` を使います。元の picker でもヘルプは開けますが、タグファイルに絶対パスが書かれていることを想定していないため、プレビューが出ません。

```lua
local mht = require "manage-help-tags"
vim.keymap.set("n", "<Leader>fh", mht.telescope(), { desc = "Help tags" })
vim.keymap.set("n", "<Leader>fH", mht.telescope { lang = "en" }, { desc = "Help tags (English)" })
```

引数はそのまま `builtin.help_tags` に渡されます。

## lazy.nvim を使わない場合

プラグインのディレクトリを自分で渡します。

```lua
require("manage-help-tags").generate_tags { "/path/to/foo.nvim", "/path/to/bar.nvim" }
```

## ライセンス

MIT
