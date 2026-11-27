---
name: verify
description: >-
  Use this skill when the user wants to validate, check, or test the Godot project health
  (e.g. says "驗證", "檢查", "測試腳本", "verify", or triggers /verify), or before pushing major refactors.
---

# Project Health & Headless Verification (`/verify`)

1. Run the deterministic verification script:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/verify/scripts/verify.ps1"
   ```
   This script rebuilds the Godot class cache if needed, then runs Godot `--headless` with `verify_project.gd` to check:
   - All `.gd` scripts under `scripts/` parse and load without errors.
   - `scenes/Main.tscn` loads cleanly.
   - Required `AssetLoader` texture paths exist in `assets/`.
   - Core unit/smoke checks on `EquipmentData`, `SkillData`, `CombatSystem`, and `SaveSystem`.
2. Report the pass/fail summary concisely in Traditional Chinese. If any check fails, list the exact error lines.
