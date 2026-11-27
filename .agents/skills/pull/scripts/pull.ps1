$ErrorActionPreference = "Stop"

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    $env:Path += ";C:\Program Files\Git\cmd"
}

$env:GIT_TERMINAL_PROMPT = "0"
$env:GCM_INTERACTIVE = "never"

Write-Host "[pull] Pulling latest changes from origin/main..."
git pull --rebase --autostash origin main

Write-Host "[pull] Refreshing Godot class cache..."
powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/verify/scripts/verify.ps1" -RebuildCache

Write-Host "`n[pull] Latest commits:"
git log -n 3 --oneline --decorate
Write-Host "`n[pull] Repository status:"
git status -sb
