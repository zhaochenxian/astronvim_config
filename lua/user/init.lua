-- lua/user/init.lua
-- Example user customizations. Put machine or personal settings here.
-- This file is loaded (safely) by `lua/polish.lua` if present.

local platform = require "platform"

-- Conda is optional. Detect its root and export $CONDA_ROOT so the relative
-- candidates below work even when conda is not on PATH.
local conda_root = platform.detect_conda_root()
if conda_root then vim.env.CONDA_ROOT = conda_root end

-- Preferred interpreter: a dedicated `neovim` env (one that has pynvim installed).
local nvim_py_dirs = {
  "~/miniconda/envs/neovim",
  "~/miniconda3/envs/neovim",
  "~/anaconda3/envs/neovim",
}
if conda_root then table.insert(nvim_py_dirs, 1, conda_root .. "/envs/neovim") end
local nvim_py = platform.first_python_in(nvim_py_dirs)

-- Otherwise the conda base env, another known install, or the system interpreter.
local base_py_dirs = { "~/miniconda", "~/miniconda3", "~/anaconda3" }
if conda_root then table.insert(base_py_dirs, 1, conda_root) end
local base_py = platform.first_python_in(base_py_dirs) or platform.system_python()

-- Fixed Python provider for pynvim-based plugins. An interpreter without the
-- pynvim module would make :checkhealth vim.provider fail, so only advertise one
-- that can actually `import neovim`; otherwise leave the global unset and let
-- Neovim's own provider probing report the (optional) warning.
local host_py = nvim_py
if not (host_py and platform.pynvim_capable(host_py)) then
  host_py = (base_py and platform.pynvim_capable(base_py)) and base_py or nil
end
vim.g.python3_host_prog = host_py

-- Python path for DAP/LSP: the active conda env or venv when one is selected.
-- platform.python_in understands both <env>/bin/python and <env>/Scripts/python.exe.
local function sync_python_path_from_env()
  local active = vim.env.VIRTUAL_ENV or vim.env.CONDA_PREFIX
  vim.g.python_path = platform.python_in(active) or host_py or platform.system_python()
end

sync_python_path_from_env()

-- GUI clients (Neovide / neovim-qt) on any OS: same font family everywhere.
vim.opt.guifont = platform.guifont()

-- Normalize conda env vars so AstroUI's virtual_env component can display them.
if vim.env.CONDA_PREFIX and not vim.env.CONDA_DEFAULT_ENV then
  vim.env.CONDA_DEFAULT_ENV = vim.fn.fnamemodify(vim.env.CONDA_PREFIX, ":t")
end

-- Re-sync after plugins load in case any overwrite python_path.
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function() vim.defer_fn(sync_python_path_from_env, 200) end,
})

-- Example: simple keymap
-- No custom file-explorer mapping here: neo-tree is already configured with <leader>e in the main config.

-- Example: format on save for lua files (only run if LSP/format available)
vim.api.nvim_create_autocmd("BufWritePre", {
  pattern = "*.lua",
  callback = function()
    local ok, _ = pcall(function() vim.lsp.buf.format { async = false } end)
    if not ok then
      -- fallback: try stylua if present
      pcall(function() vim.cmd "silent! !stylua %" end)
    end
  end,
})

-- Performance analysis commands
if pcall(require, "lazy") then
  vim.api.nvim_create_user_command(
    "LazyProfile",
    function() require("lazy").stats() end,
    { desc = "Show lazy.nvim plugin loading times" }
  )

  vim.api.nvim_create_user_command(
    "LazyUpdate",
    function() require("lazy").update() end,
    { desc = "Update all lazy.nvim plugins" }
  )
end

-- Print the platform decisions this config made (useful when switching OSes).
vim.api.nvim_create_user_command(
  "PlatformInfo",
  function()
    print(table.concat({
      "os                 = " .. platform.os,
      "is_windows         = " .. tostring(platform.is_windows),
      "python3_host_prog  = " .. tostring(vim.g.python3_host_prog),
      "python_path        = " .. tostring(vim.g.python_path),
      "conda_root         = " .. tostring(vim.env.CONDA_ROOT),
      "shell              = " .. vim.o.shell,
    }, "\n"))
  end,
  { desc = "Show detected OS, Python and shell settings" }
)

-- Treesitter parser statistics
vim.api.nvim_create_user_command("TreesitterStats", function()
  local parsers = require("nvim-treesitter.parsers").get_installed_parsers()
  local count = 0
  for _ in pairs(parsers) do
    count = count + 1
  end
  print(string.format("Installed Treesitter parsers: %d", count))
  for parser in pairs(parsers) do
    print("  - " .. parser)
  end
end, { desc = "Show installed treesitter parsers" })

-- Return a table if you want to expose functions, otherwise nil is fine
return {}
