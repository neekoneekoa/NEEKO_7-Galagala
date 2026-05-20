$ErrorActionPreference = "Stop"

function Write-Section($title) {
  Write-Host ""
  Write-Host "== $title ==" -ForegroundColor Cyan
}

function Resolve-GodotExe {
  $packageRoot = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
  if (-not (Test-Path $packageRoot)) {
    return $null
  }

  $package = Get-ChildItem $packageRoot -Directory -Filter "GodotEngine.GodotEngine*" |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

  if (-not $package) {
    return $null
  }

  $exe = Get-ChildItem $package.FullName -File -Filter "Godot_v*-stable_win64.exe" |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

  return $exe.FullName
}

Write-Section "Tooling"
git --version
python --version

$godotExe = Resolve-GodotExe
if ($godotExe) {
  Write-Host "Godot executable: $godotExe"
} else {
  Write-Host "Godot executable: not found" -ForegroundColor Yellow
}

Write-Section "Workspace"
Write-Host "Project root: $PSScriptRoot\.."
Write-Host "Git repository: $(if (Test-Path (Join-Path $PSScriptRoot '..\.git')) { 'yes' } else { 'no' })"

