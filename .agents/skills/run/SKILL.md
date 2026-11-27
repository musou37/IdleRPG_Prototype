---
name: run
description: >-
  Use this skill when the user wants to run or play the game
  (e.g. says "執行", "跑遊戲", "啟動", "玩遊戲", "run", or triggers /run).
---

# Run & Launch Game (`/run`)

1. Run the launch script:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/run/scripts/run.ps1"
   ```
2. Report concisely in Traditional Chinese that the game has been launched.
