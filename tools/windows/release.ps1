#requires -Version 7.0
# Brings a Windows release folder up to date with a build: release.ps1 -Build <dir> -Folder <dir>. The folder can be copied to another PC as it is.
# The data and save folders a player's runs leave in it are kept, and no game data comes from here, so a fresh folder holds nothing from a disc.
param(
    [Parameter(Mandatory)][string]$Build,
    [Parameter(Mandatory)][string]$Folder
)
$ErrorActionPreference = 'Stop'

# Named one by one, so that a build missing any of them fails here and not on the other PC.
$libraries = @('libc++.dll', 'libunwind.dll', 'libwinpthread-1.dll', 'SDL3.dll')
$needed = @('darkcloud.exe', 'noktus-launcher.exe', 'CREDITS.md', 'lang', 'glyphs', 'assets/datapacks', 'assets/gameplay') + $libraries
$missing = @($needed | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Build $_)) })
if ($missing.Count -gt 0) {
    throw "release: the build has no $($missing -join ', ')"
}

New-Item -ItemType Directory -Force $Folder | Out-Null
# The executables first: a game left running from this folder locks them, and the build should stop before anything has changed.
foreach ($name in 'darkcloud.exe', 'noktus-launcher.exe') {
    Copy-Item -LiteralPath (Join-Path $Build $name) -Destination $Folder -Force
}
# By name: a build folder made before the launcher's setup still holds FFmpeg's libraries, which dcdata needed.
foreach ($name in $libraries) {
    Copy-Item -LiteralPath (Join-Path $Build $name) -Destination $Folder -Force
}
# The Vulkan loader, when the build has one (acquire -VulkanLoader): a GPU driver installs its own, but a PC without one still starts.
$loader = Join-Path $Build 'vulkan-1.dll'
if (Test-Path -LiteralPath $loader) {
    Copy-Item -LiteralPath $loader -Destination $Folder -Force
}
# Folders made by older builds hold dcdata.exe and those libraries, which nothing uses now.
Remove-Item -LiteralPath (Join-Path $Folder 'dcdata.exe') -ErrorAction SilentlyContinue
Get-ChildItem -LiteralPath $Folder -Filter '*.dll' -File | Where-Object Name -Match '^(avcodec|avformat|avutil|swresample|swscale)-' |
    Remove-Item -Force
Copy-Item -LiteralPath (Join-Path $Build 'CREDITS.md') -Destination $Folder -Force
foreach ($name in 'lang', 'glyphs', 'assets') {
    $old = Join-Path $Folder $name
    if (Test-Path -LiteralPath $old) {
        Remove-Item -LiteralPath $old -Recurse -Force
    }
    Copy-Item -LiteralPath (Join-Path $Build $name) -Destination $Folder -Recurse
}
# Older build trees hold the gameplay seed dcdata read.
Remove-Item -LiteralPath (Join-Path $Folder 'assets/data.zip') -ErrorAction SilentlyContinue
# An empty data folder is where the launcher, started on its own, sets the data up, and where Play.bat points the game.
if (-not (Test-Path -LiteralPath (Join-Path $Folder 'data')) -and -not (Test-Path -LiteralPath (Join-Path $Folder 'data.zip'))) {
    New-Item -ItemType Directory (Join-Path $Folder 'data') | Out-Null
}

function Write-Launcher([string]$Name, [string[]]$Settings) {
    $lines = @('@echo off', 'pushd "%~dp0"') + $Settings + @('darkcloud.exe --data data --save save > chronicle.log 2>&1')
    Set-Content -LiteralPath (Join-Path $Folder $Name) -Value $lines -Encoding ascii
}
Write-Launcher 'Play.bat' @()
Remove-Item -LiteralPath (Join-Path $Folder 'Play HDR.bat') -ErrorAction SilentlyContinue # HDR is in Options now
Write-Host "kazarov: release folder $Folder"
