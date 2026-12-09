# Windows 使用说明

这套配置在所有平台上共用同一份文件：`lua/platform.lua` 在启动时检测操作系统，
Python 解释器、venv/conda 搜索路径、剪贴板和 GUI 字体都会自动适配。**Windows 上不需要改任何配置**。

## 0. 一键脚本（推荐）

本仓库自带 `scripts/install-windows.ps1`，在 PowerShell 里下载并运行即可：

```powershell
# 下载脚本（GitHub 直连慢时用 ghfast.top 镜像）
Invoke-WebRequest -UseBasicParsing https://ghfast.top/https://raw.githubusercontent.com/zhaochenxian/astronvim_config/main/scripts/install-windows.ps1 -OutFile install-windows.ps1

# 执行；首次打开 Neovim 后等 Mason 装完再退出
powershell -ExecutionPolicy Bypass -File .\install-windows.ps1
```

脚本会依次：winget 安装 Neovim / Git / Node.js LTS / ripgrep / fd → 安装 JetBrainsMono Nerd Font →
备份已有配置 → 克隆本仓库到 `%LOCALAPPDATA%\nvim`（直连失败自动改用镜像，成功后把 origin 改回官方地址）→
可选安装 debugpy/pynvim → 启动 Neovim。

可用参数：

| 参数 | 作用 |
|------|------|
| `-ConfigPath <path>` | 配置目录，默认 `%LOCALAPPDATA%\nvim` |
| `-RepoUrl <url>` | 仓库地址，默认官方 GitHub |
| `-MirrorPrefix <url>` | 镜像前缀，默认 `https://ghfast.top/`；传空串禁用 |
| `-SkipTools` | 不执行 winget 安装 |
| `-SkipFont` | 不安装字体 |
| `-Force` | 已有配置时不再询问，直接备份替换 |
| `-WithPython` | 额外执行 `pip install --user debugpy pynvim` |

脚本可重复运行：已经克隆好的本仓库会被复用，不会被再次备份。

## 1. 安装依赖

```powershell
winget install Neovim.Neovim
winget install Git.Git
winget install OpenJS.NodeJS.LTS   # pyright / eslint / bash-language-server 等 npm 包需要
# 可选：ripgrep 和 fd（Telescope / Snacks 搜索用）
winget install BurntSushi.ripgrep.MSVC
winget install sharkdp.fd
```

字体（任选其一）：

- 下载并安装 [JetBrainsMono Nerd Font](https://www.nerdfonts.com/font-downloads)；
- 或 `winget install DEVCOM.JetBrainsMonoNerdFont`。

然后在 Windows Terminal 的 profile 里把字体设为 **JetBrainsMonoNL Nerd Font Mono**（无连字版本）。

Python 按需安装（python.org 安装包或 conda/miniconda 均可），配置会自动探测：

- conda：`%LOCALAPPDATA%\miniconda3`、`%USERPROFILE%\miniconda3`、`%LOCALAPPDATA%\anaconda3`，以及 PATH 上的 `conda`；
- 普通 Python：PATH 上的 `python` / `python3` / `py`；
- 虚拟环境：`VIRTUAL_ENV` / `CONDA_PREFIX` 指向的目录，同时识别 `Scripts\python.exe` 和 `python.exe`。

## 2. 获取配置

Neovim 在 Windows 上读取 `%LOCALAPPDATA%\nvim`：

```powershell
# 如已有配置，先备份
if (Test-Path $env:LOCALAPPDATA\nvim) { Rename-Item $env:LOCALAPPDATA\nvim "$env:LOCALAPPDATA\nvim.bak" }

git clone https://github.com/zhaochenxian/astronvim_config $env:LOCALAPPDATA\nvim
```

网络不稳定时可用镜像克隆，然后把 origin 改回官方地址：

```powershell
git clone https://ghfast.top/https://github.com/zhaochenxian/astronvim_config $env:LOCALAPPDATA\nvim
Set-Location $env:LOCALAPPDATA\nvim
git remote set-url origin https://github.com/zhaochenxian/astronvim_config.git
```

也可以把仓库放在任意位置，再建目录链接（需要开发者模式或管理员权限）：

```powershell
New-Item -ItemType SymbolicLink -Path $env:LOCALAPPDATA\nvim -Target D:\code\nvim-config
```

## 3. 首次启动

```powershell
nvim
```

lazy.nvim 会自动安装插件，Mason 会自动安装 LSP / formatter / debugger。**等待 Mason 完成后再退出**，
否则可能装到一半。装完后在 Neovim 内检查：

```vim
:Mason          " 不应有 pending / installing
:checkhealth
:PlatformInfo   " 打印识别到的 OS、Python、shell
```

打开一个 Python / Lua 文件，用 `:LspInfo` 确认 pyright / lua_ls 已挂载；补全由 blink.cmp 提供。

## 4. 与平台相关的行为

| 项目 | Windows 行为 |
|------|--------------|
| 剪贴板 | 自动设置 `clipboard=unnamedplus`，使用 Neovim 内置 provider，无需外部工具 |
| Python provider | 优先 `<conda root>\envs\neovim\python.exe`，否则 conda base，最后 PATH 上的 `python`；仅在该解释器能 `import neovim`（装了 pynvim）时才写入 `g:python3_host_prog` |
| venv-selector | 保留插件自带的 `python.exe` 默认搜索；若设置了 `CONDA_ROOT`，额外加入该根目录下的 env |
| DAP | `current_python()` 返回 `Scripts\python.exe` 或 `python.exe`；调试前需在所选环境 `pip install debugpy` |
| GUI 字体 | 自动设置 `guifont=JetBrainsMonoNL Nerd Font Mono:h12`（Neovide / neovim-qt 生效） |
| shell | 沿用 Neovim 默认（%COMSPEC% / PowerShell），配置里没有硬编码 zsh |

## 5. 本地复现 CI

CI（`.github/workflows/lint.yml`）使用 selene + stylua。Windows 上可这样装：

```powershell
cargo install selene stylua      # 需要 Rust
# 或者
scoop install selene stylua
```

在仓库根目录运行（与 CI 一致）：

```powershell
selene .
stylua --check .
```

## 6. 常见问题

- **`:PlatformInfo` 里 python3_host_prog 为空**：说明没找到带 pynvim 的解释器。装一个 Python
  （加入 PATH）或把 conda 根目录设到 `CONDA_ROOT`，然后在该环境里 `pip install pynvim`。
  仅用到 DAP/LSP 的话不是必须的（这两者走 venv-selector 和自己的 pythonPath）。
- **Mason 装包很慢/失败**：npm 包走的是默认 registry，可先配置 npm 镜像；再 `:Mason` 里手动重装。
- **搜索报 "rg not found"**：装 ripgrep 和 fd（见第 1 节），或 `:Mason` 安装对应包。
- **字体图标是方块**：确认终端字体是 Nerd Font 的 Mono 版本，并重启终端。
