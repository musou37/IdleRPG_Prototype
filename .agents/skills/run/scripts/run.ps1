$ErrorActionPreference = "Stop"

$godotRoot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"
$godot = Get-ChildItem -Path $godotRoot -Filter "Godot_*_win64.exe" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -notlike "*_console.exe" } |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName

if (-not $godot -or -not (Test-Path $godot)) {
    Write-Error "[run] Godot executable not found under $godotRoot."
    exit 1
}

if (-not (Test-Path ".godot\global_script_class_cache.cfg")) {
    Write-Host "[run] Rebuilding Godot class cache..."
    powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/verify/scripts/verify.ps1" -RebuildCache
}

Start-Process $godot -ArgumentList "--path `"$PWD`" --position 200,50"
Write-Host "[run] Launched Godot: $godot"
