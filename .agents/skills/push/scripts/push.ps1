param(
    [string]$Message = ""
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    $env:Path += ";C:\Program Files\Git\cmd"
}

$env:GIT_TERMINAL_PROMPT = "0"
$env:GCM_INTERACTIVE = "never"

$changes = git status --porcelain
if ($changes) {
    if ([string]::IsNullOrWhiteSpace($Message)) {
        $Message = "Auto backup: $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    }
    Write-Host "[push] Staging and committing changes..."
    git add -A
    git commit -m $Message
} else {
    Write-Host "[push] Working tree clean; skipping commit."
}

Write-Host "[push] Syncing and pushing to origin/main..."
git pull --rebase --autostash origin main
git push -u origin main

Write-Host "`n[push] Current HEAD & status:"
git log -n 1 --oneline --decorate
git status -sb
