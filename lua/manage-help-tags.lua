---@class ManageHelpTags
---@field private dir? string
---@field private _cache? table<string, table<string, string>>
local M = {}

---@class ManageHelpTagsUserOpts
---@field auto_generate? boolean Merge all help tags after lazy.nvim changes plugins (default: `true`)
---@field dir? string Directory to store merged help tags (default: `stdpath("config")/after/doc`)

---@param opts? ManageHelpTagsUserOpts
function M.setup(opts)
  opts = vim.tbl_extend(
    "force",
    { auto_generate = true, dir = vim.fs.joinpath(vim.fn.stdpath "config", "after", "doc") },
    opts or {}
  )
  vim.validate("auto_generate", opts.auto_generate, "boolean")
  vim.validate("dir", opts.dir, "string")
  M.dir = vim.fs.normalize(opts.dir)
  M.prepare_dir()

  if opts.auto_generate then
    vim.api.nvim_create_autocmd("User", {
      group = vim.api.nvim_create_augroup("manage-help-tags", {}),
      pattern = { "LazyInstall", "LazyUpdate", "LazyRestore", "LazyClean" },
      callback = function()
        M.generate_tags()
      end,
    })
  end
end

function M.info(...)
  pcall(vim.notify, ...)
end

---@param dirs? string[] Plugin directories (default: all plugins managed by lazy.nvim)
---@return nil
function M.generate_tags(dirs)
  dirs = dirs or M.lazy_dirs()
  if not dirs then
    M.info("lazy.nvim is not found. Pass the plugin directories to generate_tags().", vim.log.levels.ERROR)
    return
  end
  M.info "Start generating tags"
  local result = {}
  for _, dir in ipairs(dirs) do
    M.gather_tags(result, vim.fs.joinpath(dir, "doc"))
  end
  for tags, lines in pairs(result) do
    local joined = vim
      .iter(lines)
      :map(function(fields)
        return table.concat(fields, "\t")
      end)
      :totable()
    table.sort(joined)
    vim.fn.writefile(joined, vim.fs.joinpath(M.dir, tags))
  end
  M._cache = nil
  M.info "Finish generating tags"
end

---@param opts? { lang?: string } Options for `telescope.builtin.help_tags`
---@return fun(): nil
function M.telescope(opts)
  return function()
    local o = vim.tbl_extend("force", {
      entry_index = {
        -- telescope.nvim looks up help files by their base names, so it cannot
        -- resolve the absolute paths in the merged tags by itself.
        filename = function(t, _)
          local tag, lang = t.value:match "^(.*)@(..)$"
          return tag and vim.tbl_get(M.cache(), tag, lang)
        end,
      },
    }, vim.deepcopy(opts or {}))
    require("telescope.builtin").help_tags(o)
  end
end

-- Create the directory and make :help search it. This has to be done before
-- generating tags, because Nvim remembers that a directory in 'runtimepath' did
-- not exist and lazy.nvim drops such directories from the option.
---@private
---@return nil
function M.prepare_dir()
  local created = not vim.uv.fs_stat(M.dir)
  vim.fn.mkdir(M.dir, "p")
  local parent = vim.fs.dirname(M.dir)
  local listed = vim.iter(vim.opt.runtimepath:get()):any(function(path)
    return vim.fs.normalize(path) == parent
  end)
  if not listed then
    vim.opt.runtimepath:append(parent)
  elseif created then
    vim.o.runtimepath = vim.o.runtimepath
  end
end

---@private
---@return string[]?
function M.lazy_dirs()
  local ok, lazy = pcall(require, "lazy")
  if not ok then
    return
  end
  return vim
    .iter(lazy.plugins())
    :map(function(plugin)
      return plugin.dir
    end)
    :totable()
end

---@private
---@param result table<string, string[][]>
---@param doc string
function M.gather_tags(result, doc)
  if not vim.uv.fs_stat(doc) then
    return
  end
  for name, typ in vim.fs.dir(doc) do
    if typ == "file" and (name == "tags" or name:match "^tags(%-..)$") then
      result[name] = result[name] or {}
      for line in io.lines(vim.fs.joinpath(doc, name)) do
        local fields = vim.split(line, "\t")
        if #fields == 3 and fields[1] ~= "!_TAG_FILE_ENCODING" then
          local is_absolute = fields[2]:match "^/" or fields[2]:match "^%a:[/\\]"
          local path = is_absolute and fields[2] or vim.fs.joinpath(doc, fields[2])
          table.insert(result[name], { fields[1], path, fields[3] })
        end
      end
    end
  end
end

---@private
---@param source table<string, string[][]>
---@return table<string, table<string, string>>
function M.make_cache(source)
  local cache = {}
  for tags, lines in pairs(source) do
    local lang = tags == "tags" and "en" or tags:match "^tags%-(..)$"
    for _, fields in ipairs(lines) do
      cache[fields[1]] = cache[fields[1]] or {}
      cache[fields[1]][lang] = fields[2]
    end
  end
  return cache
end

---@private
---@return table<string, table<string, string>>
function M.cache()
  if not M._cache then
    local source = {}
    M.gather_tags(source, M.dir)
    M._cache = M.make_cache(source)
  end
  return M._cache
end

return M
