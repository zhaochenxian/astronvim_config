-- treesitter_compat.lua
-- Neovim 0.12 changed vim.treesitter.query capture semantics: each capture id in
-- `match` now maps to a *list* of nodes instead of a single node. nvim-treesitter's
-- master branch (pinned by AstroNvim v5) still assumes a single node, so predicates
-- and directives like set-lang-from-mimetype! crash with:
--   treesitter.lua:197: attempt to call method 'range' (a nil value)
-- This module rewrites the vulnerable spots in nvim-treesitter/query_predicates.lua
-- to tolerate both shapes. It is idempotent and wired into the plugin spec as a
-- lazy `build` hook, so a reinstall or update re-applies it automatically.

local M = {}

local MARKER = "treesitter-compat-0.12"
local HELPER = table.concat({
  "",
  "-- " .. MARKER .. ": Neovim 0.12 hands predicates/directives a list of nodes per capture id.",
  "local function compat_node(value)",
  '  if type(value) == "table" and value[1] ~= nil then return value[1] end',
  "  return value",
  "end",
  "",
}, "\n")

local REPLACEMENTS = {
  { "local node = match[pred[2]]", "local node = compat_node(match[pred[2]])" },
  { "local node = match[capture_id]", "local node = compat_node(match[capture_id])" },
  { "local node = match[id]", "local node = compat_node(match[id])" },
}

---Patch one query_predicates.lua file in place. Returns true when the file changed.
---@param path string
---@return boolean
function M.patch(path)
  local file = io.open(path, "r")
  if not file then return false end
  local source = file:read "*a"
  file:close()

  if source:find(MARKER, 1, true) then return false end

  local anchor = 'local query = require "vim.treesitter.query"'
  if not source:find(anchor, 1, true) then return false end
  source = source:gsub(vim.pesc(anchor), anchor .. "\n" .. HELPER, 1)

  for _, pair in ipairs(REPLACEMENTS) do
    source = source:gsub(vim.pesc(pair[1]), pair[2])
  end

  local out = io.open(path, "w")
  if not out then return false end
  out:write(source)
  out:close()
  return true
end

---Patch the installed nvim-treesitter plugin. Safe to call when it is not installed yet.
---@return boolean changed
function M.apply()
  local path = vim.fn.stdpath "data" .. "/lazy/nvim-treesitter/lua/nvim-treesitter/query_predicates.lua"
  if vim.uv.fs_stat(path) == nil then return false end
  return M.patch(path)
end

return M
