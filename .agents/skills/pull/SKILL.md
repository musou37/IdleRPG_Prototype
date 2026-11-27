---
name: pull
description: >-
  Use this skill when the user wants to download, pull, or sync the latest project changes from GitHub
  (e.g. says "下載", "同步", "下載同步", "更新進度", "pull", or triggers /pull).
---

# Download & Sync from GitHub (`/pull`)

1. Run the deterministic sync script:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/pull/scripts/pull.ps1"
   ```
2. Read `PROGRESS.md` in the workspace root to load the latest cross-machine context.
3. Report in Traditional Chinese:
   - Sync status and latest commits.
   - Brief summary of recent progress and next steps from `PROGRESS.md`.
   - If authentication fails (`terminal prompts disabled`), remind the user to double-click `Sync_Pull.bat` once to authorize GitHub in their browser.
