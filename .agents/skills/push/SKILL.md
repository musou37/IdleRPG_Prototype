---
name: push
description: >-
  Use this skill when the user wants to upload, backup, or push local project changes to GitHub
  (e.g. says "上傳", "備份", "上傳備份", "push", or triggers /push).
---

# Upload & Backup to GitHub (`/push`)

1. **Update `PROGRESS.md`**: Summarize the current session's completed work, architectural decisions, and next steps in `PROGRESS.md`.
2. **Run the deterministic push script** (passing a clear commit message summarizing the changes):
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/push/scripts/push.ps1" -Message "<summary of changes>"
   ```
3. **Report in Traditional Chinese**:
   - Commit ID, synced file summary, and `PROGRESS.md` handoff summary.
   - If authentication fails (`terminal prompts disabled`), remind the user to double-click `Sync_Push.bat` once to authorize GitHub in their browser.
