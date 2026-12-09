-- platform.lua
-- Cross-platform helpers: the config detects macOS / Linux / Windows once and
-- uses these helpers instead of hard-coding Unix paths. This keeps the same
-- repo working on a Windows machine without editing anything.
--
-- Conventions:
--  - Paths use forward slashes internally; Neovim's C APIs accept them on
--    Windows too, and `vim.fn.executable` resolves .exe through PATHEXT.
--  - Python executables are looked up in both layouts:
--      Unix venv/conda env: <root>/bin/python
--      Windows:            <root>/python.exe and <root>/Scripts/python.exe

local M = {}

local uname = vim.uv.os_uname()

M.os = uname.sysname or "Unknown"
M.is_windows = vim.fn.has "win32" == 1
M.is_mac = M.os == "Darwin"
M.is_linux = M.os ~= "Darwin" and M.os ~= "Windows_NT"

local PYTHON_RELATIVE = {
  "bin/python3",
  "bin/python",
  "python.exe",
  "python3.exe",
  "Scripts/python.exe",
}

---Return the first executable among candidate paths (skips nil/empty entries).
---@param candidates (string|nil)[]
---@return string|nil
function M.first_executable(candidates)
  for _, path in ipairs(candidates) do
    if type(path) == "string" and path ~= "" then
      local expanded = vim.fn.expand(path)
      if vim.fn.executable(expanded) == 1 or vim.uv.fs_stat(expanded) ~= nil then return expanded end
    end
  end
end

---Python executable inside a directory, in either Unix or Windows layout.
---@param dir string|nil
---@return string|nil
function M.python_in(dir)
  if type(dir) ~= "string" or dir == "" then return nil end
  local root = vim.fn.expand(dir)
  for _, relative in ipairs(PYTHON_RELATIVE) do
    local candidate = root .. "/" .. relative
    if vim.fn.executable(candidate) == 1 then return candidate end
  end
end

---First python found in any of the given directories.
---@param dirs (string|nil)[]
---@return string|nil
function M.first_python_in(dirs)
  for _, dir in ipairs(dirs) do
    local python = M.python_in(dir)
    if python then return python end
  end
end

---Python from PATH: python3 first on Unix, python.exe first on Windows.
---@return string|nil
function M.system_python()
  local names = M.is_windows and { "python", "python3", "py" } or { "python3", "python" }
  for _, name in ipairs(names) do
    local exe = vim.fn.exepath(name)
    if exe ~= "" and vim.fn.executable(exe) == 1 then return exe end
  end
end

---Common conda root locations for this OS, most reliable first.
---@return string[]
function M.conda_root_candidates()
  local roots = {}

  local function add(root)
    if type(root) == "string" and root ~= "" then roots[#roots + 1] = root end
  end

  add(vim.env.MAMBA_ROOT_PREFIX)
  add(vim.env.CONDA_ROOT)

  -- CONDA_PREFIX points at an env (…/envs/name); strip it back to the root.
  local prefix = vim.env.CONDA_PREFIX
  if prefix and prefix ~= "" then
    local root = prefix:gsub("/envs/.*$", ""):gsub("\\envs\\.*$", "")
    add(root)
  end

  local conda_exe = vim.fn.exepath "conda"
  if conda_exe ~= "" then add(vim.fn.fnamemodify(conda_exe, ":h:h")) end

  add "~/miniconda3"
  add "~/miniconda"
  add "~/anaconda3"
  add "~/opt/miniconda3"

  if M.is_windows then
    add(vim.env.LOCALAPPDATA and (vim.env.LOCALAPPDATA .. "/miniconda3"))
    add(vim.env.LOCALAPPDATA and (vim.env.LOCALAPPDATA .. "/anaconda3"))
    add(vim.env.USERPROFILE and (vim.env.USERPROFILE .. "/miniconda3"))
  end

  return roots
end

---Detect the conda installation root, or nil when conda is not installed.
---@return string|nil
function M.detect_conda_root()
  for _, root in ipairs(M.conda_root_candidates()) do
    if M.python_in(root) then return vim.fn.expand(root) end
  end
end

---Whether a python interpreter can `import neovim` (has the pynvim package).
---Only such an interpreter may be advertised through `g:python3_host_prog`; pointing
---Neovim at one without pynvim makes the provider health check fail.
---@param python string|nil
---@return boolean
function M.pynvim_capable(python)
  if type(python) ~= "string" or python == "" then return false end
  local ok = pcall(vim.fn.system, { python, "-c", "import neovim" })
  return ok and vim.v.shell_error == 0
end

---GUI font used when Neovim runs in a GUI client (Neovide, neovim-qt, …).
---The family exists on every OS once the Nerd Font package is installed.
---@return string
function M.guifont() return "JetBrainsMonoNL Nerd Font Mono:h12" end

return M
