#Requires -Version 5.1
<#
.SYNOPSIS
    Bootstrap the AstroNvim v5 configuration in this repository on Windows.

.DESCRIPTION
    Installs Neovim, Git, Node.js, ripgrep and fd with winget, installs the
    JetBrainsMono Nerd Font, clones this repository to %LOCALAPPDATA%\nvim
    (falling back to the ghfast.top mirror when GitHub is unreachable), then
    starts Neovim so lazy.nvim and Mason can install plugins and tools.

    Safe to re-run: an existing config is backed up first (prompted unless
    -Force is given), and an already-cloned copy of this repository is reused.

.PARAMETER ConfigPath
    Neovim config directory. Defaults to %LOCALAPPDATA%\nvim.

.PARAMETER RepoUrl
    Git URL of this configuration. Defaults to the official GitHub URL.

.PARAMETER MirrorPrefix
    Prefix used to build a fallback clone URL, e.g. https://ghfast.top/ .
    Pass an empty string to disable the mirror.

.PARAMETER SkipTools
    Do not install Neovim/Git/Node/ripgrep/fd with winget.

.PARAMETER SkipFont
    Do not try to install the JetBrainsMono Nerd Font.

.PARAMETER Force
    Back up and replace an existing config without asking.

.PARAMETER WithPython
    After cloning, run "pip install --user debugpy pynvim" for the detected
    python, enabling the DAP debugger and Neovim's python provider.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install-windows.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install-windows.ps1 -SkipFont -WithPython
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $env:LOCALAPPDATA "nvim"),
    [string]$RepoUrl = "https://github.com/zhaochenxian/astronvim_config",
    [string]$MirrorPrefix = "https://ghfast.top/",
    [switch]$SkipTools,
    [switch]$SkipFont,
    [switch]$Force,
    [switch]$WithPython
)

$ErrorActionPreference = "Stop"
if (Test-Path variable:PSNativeCommandUseErrorActionPreference) {
    Set-Variable -Name PSNativeCommandUseErrorActionPreference -Value $false
}

function Write-Step([string]$Message) { Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok([string]$Message) { Write-Host "[ok] $Message" -ForegroundColor Green }
function Write-Warn([string]$Message) { Write-Host "[!] $Message" -ForegroundColor Yellow }

function Test-CommandExists([string]$Name) {
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Update-SessionPath {
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machinePath;$userPath"
}

function Install-Package([string]$Id, [string]$CommandName, [string]$DisplayName) {
    if (Test-CommandExists $CommandName) {
        Write-Ok "$DisplayName already installed"
        return
    }

    if (-not (Test-CommandExists "winget")) {
        Write-Warn "winget not available; install $DisplayName manually and re-run this script."
        return
    }

    Write-Step "Installing $DisplayName ($Id)"
    winget install --id $Id -e --accept-package-agreements --accept-source-agreements --disable-interactivity
    Update-SessionPath

    if (Test-CommandExists $CommandName) {
        Write-Ok "$DisplayName installed"
    } else {
        Write-Warn "$DisplayName is still not on PATH; open a new terminal and install it manually if needed."
    }
}

function Install-NerdFont {
    if ($SkipFont) { return }

    Write-Step "Installing JetBrainsMono Nerd Font"
    if (-not (Test-CommandExists "winget")) {
        Write-Warn "winget not available; download the font from https://www.nerdfonts.com/font-downloads"
        return
    }

    winget install --id DEVCOM.JetBrainsMonoNerdFont -e --accept-package-agreements --accept-source-agreements --disable-interactivity
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "Font installed. Set the terminal font to JetBrainsMonoNL Nerd Font Mono."
    } else {
        Write-Warn "Font package was not installed automatically; download it from https://www.nerdfonts.com/font-downloads"
    }
}

function Backup-ExistingConfig {
    if (-not (Test-Path -LiteralPath $ConfigPath)) { return }

    if (-not $Force) {
        $answer = Read-Host "Config already exists at $ConfigPath. Move it aside and continue? [y/N]"
        if ($answer -notmatch "^(y|yes)$") {
            Write-Warn "Aborted; nothing was changed."
            exit 1
        }
    }

    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $backup = "$ConfigPath.bak-$stamp"
    Move-Item -LiteralPath $ConfigPath -Destination $backup
    Write-Ok "Existing config moved to $backup"
}

function Test-ThisRepo([string]$Path) {
    if (-not (Test-Path -LiteralPath (Join-Path $Path "init.lua"))) { return $false }
    if (-not (Test-Path -LiteralPath (Join-Path $Path ".git"))) { return $false }

    $origin = git -C $Path remote get-url origin 2>$null
    return ($origin -match "zhaochenxian/astronvim_config")
}

function Get-ConfigRepo {
    if (Test-ThisRepo $ConfigPath) {
        Write-Ok "This config is already cloned at $ConfigPath"
        return
    }

    Write-Step "Cloning config into $ConfigPath"
    $urls = @($RepoUrl)
    if ($MirrorPrefix.Trim() -ne "") {
        $urls += ($MirrorPrefix.TrimEnd("/") + "/" + $RepoUrl)
    }

    foreach ($url in $urls) {
        Write-Host "    git clone $url"
        git clone $url $ConfigPath
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath (Join-Path $ConfigPath "init.lua"))) {
            if ($url -ne $RepoUrl) {
                git -C $ConfigPath remote set-url origin $RepoUrl
                Write-Ok "Cloned from mirror; origin reset to $RepoUrl"
            } else {
                Write-Ok "Cloned from $url"
            }
            return
        }
        if (Test-Path -LiteralPath $ConfigPath) {
            Remove-Item -LiteralPath $ConfigPath -Recurse -Force
        }
    }

    throw "git clone failed for every URL. Check the network or clone manually."
}

function Install-PythonHelpers {
    if (-not $WithPython) { return }

    if (-not (Test-CommandExists "python")) {
        Write-Warn "python not found; skipping debugpy/pynvim installation."
        return
    }

    Write-Step "Installing debugpy and pynvim for python"
    python -m pip install --user --disable-pip-version-check debugpy pynvim
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "debugpy and pynvim installed"
    } else {
        Write-Warn "pip install failed; run it manually in the interpreter you use for Python work."
    }
}

function Start-Neovim {
    $nvim = Get-Command nvim -ErrorAction SilentlyContinue
    if (-not $nvim) {
        $candidate = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\nvim.exe"
        if (Test-Path -LiteralPath $candidate) {
            $nvim = Get-Item -LiteralPath $candidate
        }
    }

    if (-not $nvim) {
        Write-Warn "nvim was not found. Open a new terminal and run: nvim"
        return
    }

    Write-Step "Starting Neovim (first launch installs plugins and Mason tools; do not quit early)"
    & $nvim.Source
}

Write-Host ""
Write-Host "Neovim config bootstrap for Windows" -ForegroundColor White
Write-Host "  config dir : $ConfigPath"
Write-Host "  repository : $RepoUrl"
Write-Host ""

if (-not $SkipTools) {
    Install-Package "Neovim.Neovim" "nvim" "Neovim"
    Install-Package "Git.Git" "git" "Git"
    Install-Package "OpenJS.NodeJS.LTS" "node" "Node.js LTS"
    Install-Package "BurntSushi.ripgrep.MSVC" "rg" "ripgrep"
    Install-Package "sharkdp.fd" "fd" "fd"
} else {
    Update-SessionPath
}

Install-NerdFont

if (-not (Test-CommandExists "git")) {
    throw "git is required but was not found. Install Git and re-run this script."
}

if (-not (Test-ThisRepo $ConfigPath)) {
    Backup-ExistingConfig
}
Get-ConfigRepo
Install-PythonHelpers

Write-Host ""
Write-Ok "Setup finished. Inside Neovim run :PlatformInfo, :Mason and :checkhealth."
Write-Ok "Full Windows notes: docs/WINDOWS.md"
Write-Host ""

Start-Neovim
