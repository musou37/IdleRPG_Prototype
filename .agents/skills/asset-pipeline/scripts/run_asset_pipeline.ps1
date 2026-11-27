param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("bg", "sprite", "attack", "chest_variants")]
    [string]$Mode,

    [Parameter(Mandatory = $true)]
    [string]$InputPath,

    [string]$OutputRes = "",

    [int]$Size = 256,

    [string]$ProtectUV = "",

    [switch]$SkipInnerHoles
)

$ErrorActionPreference = "Stop"

$godotRoot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"
$godotConsole = Get-ChildItem -Path $godotRoot -Filter "Godot_*_win64_console.exe" -Recurse -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName

if (-not $godotConsole -or -not (Test-Path $godotConsole)) {
    Write-Error "[asset-pipeline] Godot console binary not found under $godotRoot."
    exit 1
}

$argsList = @(
    "--headless",
    "--path", "$PWD",
    "--script", ".agents/skills/asset-pipeline/scripts/process_asset.gd",
    "--",
    "--mode=$Mode",
    "--input=$InputPath",
    "--size=$Size"
)

if (-not [string]::IsNullOrWhiteSpace($OutputRes)) {
    $argsList += "--output=$OutputRes"
}
if (-not [string]::IsNullOrWhiteSpace($ProtectUV)) {
    $argsList += "--protect-uv=$ProtectUV"
}
if ($SkipInnerHoles) {
    $argsList += "--skip-inner-holes"
}

& $godotConsole @argsList
exit $LASTEXITCODE
