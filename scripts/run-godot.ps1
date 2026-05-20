$ErrorActionPreference = "Stop"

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

$godotExe = Resolve-GodotExe
if (-not $godotExe) {
  throw "Godot executable not found. Run .\scripts\check-env.ps1 first."
}

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Start-Process -FilePath $godotExe -ArgumentList @("--path", $projectRoot)
