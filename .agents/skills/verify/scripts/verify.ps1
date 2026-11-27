param(
    [switch]$RebuildCache
)

$ErrorActionPreference = "Stop"

function Update-GodotClassCache {
    $cacheDir = ".godot"
    if (-not (Test-Path $cacheDir)) {
        New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
    }
    $entries = @()
    $gdFiles = Get-ChildItem -Path "scripts" -Filter "*.gd" -Recurse | Sort-Object FullName
    foreach ($f in $gdFiles) {
        $lines = Get-Content -Path $f.FullName -TotalCount 20 -Encoding UTF8
        $className = ""
        $baseName = "RefCounted"
        foreach ($line in $lines) {
            if ($line -match '^\s*class_name\s+([A-Za-z0-9_]+)') {
                $className = $Matches[1]
            } elseif ($line -match '^\s*extends\s+([A-Za-z0-9_]+)') {
                $baseName = $Matches[1]
            }
        }
        if ($className -ne "") {
            $rel = $f.FullName.Substring($PWD.Path.Length + 1).Replace('\', '/')
            $entries += "{`n`"base`": &`"$baseName`",`n`"class`": &`"$className`",`n`"icon`": `"`",`n`"is_abstract`": false,`n`"is_tool`": false,`n`"language`": &`"GDScript`",`n`"path`": `"res://$rel`"`n}"
        }
    }
    $content = "list=[" + ($entries -join ", ") + "]`n"
    [System.IO.File]::WriteAllText((Join-Path $PWD ".godot\global_script_class_cache.cfg"), $content, [System.Text.UTF8Encoding]::new($false))
    Write-Host "[verify] Generated .godot\global_script_class_cache.cfg ($($entries.Count) classes)."
}

$godotRoot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"
$godotConsole = Get-ChildItem -Path $godotRoot -Filter "Godot_*_win64_console.exe" -Recurse -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending |
    Select-Object -First 1 -ExpandProperty FullName

if (-not $godotConsole -or -not (Test-Path $godotConsole)) {
    Write-Error "[verify] Godot console binary not found under $godotRoot."
    exit 1
}

if ($RebuildCache -or -not (Test-Path ".godot\global_script_class_cache.cfg")) {
    Update-GodotClassCache
}

Write-Host "[verify] Running headless project verification..."
& $godotConsole --headless --path "$PWD" --script ".agents/skills/verify/scripts/verify_project.gd"
$exitCode = $LASTEXITCODE
if ($exitCode -ne 0) {
    Write-Error "[verify] Verification failed with exit code $exitCode."
    exit $exitCode
}
Write-Host "[verify] All verification checks passed."
