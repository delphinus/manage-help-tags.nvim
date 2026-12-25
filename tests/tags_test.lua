-- Test merging help tags in lua/manage-help-tags.lua
-- Run: nvim --headless -u NONE --noplugin -l tests/tags_test.lua

package.path = vim.fn.getcwd() .. "/lua/?.lua;" .. package.path

local M = require "manage-help-tags"
M.info = function() end

local pass_count = 0
local fail_count = 0

local function assert_eq(actual, expected, msg)
  if vim.deep_equal(actual, expected) then
    pass_count = pass_count + 1
  else
    fail_count = fail_count + 1
    print("FAIL: " .. msg)
    print("  expected: " .. vim.inspect(expected))
    print("  actual:   " .. vim.inspect(actual))
  end
end

local root = vim.fs.normalize(vim.fn.tempname())
local config = root .. "/config/after"
local original_rtp = vim.o.runtimepath

---@param plugin string
---@param file string
---@param tag string
---@param tags string
local function add_help(plugin, file, tag, tags)
  local doc = ("%s/%s/doc"):format(root, plugin)
  vim.fn.mkdir(doc, "p")
  vim.fn.writefile({ ("*%s*"):format(tag) }, doc .. "/" .. file)
  vim.fn.writefile({ ("%s\t%s\t/*%s*"):format(tag, file, tag) }, doc .. "/" .. tags, "a")
end

local function test(name, fn)
  vim.fn.delete(root, "rf")
  vim.o.runtimepath = original_rtp
  package.loaded.lazy = nil
  M._cache = nil
  M.setup { dir = config .. "/doc" }
  local ok, err = pcall(fn)
  if not ok then
    fail_count = fail_count + 1
    print("ERROR: " .. name .. ": " .. tostring(err))
  end
end

local function stub_lazy(...)
  local plugins = vim.tbl_map(function(name)
    return { dir = root .. "/" .. name }
  end, { ... })
  package.loaded.lazy = {
    plugins = function()
      return plugins
    end,
  }
end

test("tags are merged per language with absolute paths", function()
  add_help("foo", "foo.txt", "foo-tag", "tags")
  add_help("foo", "foo.jax", "foo-tag", "tags-ja")
  add_help("bar", "bar.txt", "bar-tag", "tags")
  M.generate_tags { root .. "/foo", root .. "/bar", root .. "/no-doc" }
  assert_eq(vim.fn.readfile(config .. "/doc/tags"), {
    ("bar-tag\t%s/bar/doc/bar.txt\t/*bar-tag*"):format(root),
    ("foo-tag\t%s/foo/doc/foo.txt\t/*foo-tag*"):format(root),
  }, "tags")
  assert_eq(vim.fn.readfile(config .. "/doc/tags-ja"), {
    ("foo-tag\t%s/foo/doc/foo.jax\t/*foo-tag*"):format(root),
  }, "tags-ja")
end)

test(":help opens a page of a plugin outside of 'runtimepath'", function()
  add_help("foo", "foo.txt", "foo-tag", "tags")
  assert_eq(pcall(vim.cmd.help, "foo-tag"), false, "before generating")
  M.generate_tags { root .. "/foo" }
  vim.cmd.help "foo-tag"
  assert_eq(vim.uv.fs_realpath(vim.api.nvim_buf_get_name(0)), vim.uv.fs_realpath(root .. "/foo/doc/foo.txt"), "page")
  vim.cmd.helpclose()
end)

test("setup() adds the directory to 'runtimepath' only once", function()
  local function count()
    return #vim.tbl_filter(function(path)
      return path == config
    end, vim.opt.runtimepath:get())
  end
  assert_eq(count(), 1, "added")
  M.setup { dir = config .. "/doc" }
  assert_eq(count(), 1, "not added again")
end)

test("setup() makes a missing directory in 'runtimepath' searchable", function()
  add_help("foo", "foo.txt", "foo-tag", "tags")
  vim.fn.delete(config, "rf")
  vim.o.runtimepath = original_rtp .. "," .. config
  pcall(vim.cmd.help, "foo-tag")
  M.setup { dir = config .. "/doc" }
  M.generate_tags { root .. "/foo" }
  assert_eq(pcall(vim.cmd.help, "foo-tag"), true, "found")
  vim.cmd "silent! helpclose"
end)

test("lazy.nvim events regenerate tags", function()
  add_help("foo", "foo.txt", "foo-tag", "tags")
  stub_lazy "foo"
  for _, event in ipairs { "LazyInstall", "LazyUpdate", "LazyRestore", "LazyClean" } do
    vim.fn.delete(config .. "/doc/tags")
    vim.api.nvim_exec_autocmds("User", { pattern = event })
    assert_eq(vim.fn.filereadable(config .. "/doc/tags"), 1, event)
  end
end)

test("auto_generate = false leaves the events alone", function()
  add_help("foo", "foo.txt", "foo-tag", "tags")
  stub_lazy "foo"
  vim.api.nvim_create_augroup("manage-help-tags", {})
  M.setup { dir = config .. "/doc", auto_generate = false }
  vim.api.nvim_exec_autocmds("User", { pattern = "LazyUpdate" })
  assert_eq(vim.fn.filereadable(config .. "/doc/tags"), 0, "no tags")
end)

test("telescope() resolves file names in the entry's language", function()
  add_help("foo", "foo.txt", "foo-tag", "tags")
  add_help("foo", "foo.jax", "foo-tag", "tags-ja")
  local called
  package.loaded["telescope.builtin"] = {
    help_tags = function(opts)
      called = opts
    end,
  }
  M.generate_tags { root .. "/foo" }
  M.telescope { lang = "ja" }()
  local filename = called.entry_index.filename
  assert_eq(called.lang, "ja", "lang is passed")
  assert_eq(filename { value = "foo-tag@ja" }, root .. "/foo/doc/foo.jax", "ja")
  assert_eq(filename { value = "foo-tag@en" }, root .. "/foo/doc/foo.txt", "en")
  assert_eq(filename { value = "unknown@en" }, nil, "unknown tag")

  add_help("bar", "bar.txt", "bar-tag", "tags")
  M.generate_tags { root .. "/foo", root .. "/bar" }
  assert_eq(filename { value = "bar-tag@en" }, root .. "/bar/doc/bar.txt", "cache is refreshed")
end)

vim.fn.delete(root, "rf")
print(("%d passed, %d failed"):format(pass_count, fail_count))
if fail_count > 0 then
  os.exit(1)
end
