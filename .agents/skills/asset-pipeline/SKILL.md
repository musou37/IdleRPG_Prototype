---
name: asset-pipeline
description: >-
  Use this skill ONLY when the user explicitly requests generating, replacing, or post-processing
  official game art assets (cutout/background removal, cropping, resizing to IdleRPG_Prototype specs).
  Do NOT invoke proactively during gameplay-first prototyping.
---

# Asset Processing Pipeline (`asset-pipeline`)

## Standard Sizes (SSOT: `assets/README_美術替換說明.md`)
- Backgrounds (`--mode bg`): `720×310` → `res://assets/backgrounds/`
- Cut-In portrait (`--mode sprite`): `440×440` → `res://assets/cutin/`
- Idle sprites (`--mode sprite`): hero / normal monster `256×256`, boss `280×280` → `res://assets/sprites/`
- Attack sprites with slash trail (`--mode attack`): hero / normal `280×280`, boss `300×300` → `res://assets/sprites/`
- Icons (`--mode sprite`): `128×128` → `res://assets/icons/`
- Chests (`--mode sprite` + optional `--mode chest_variants`): `260×260` (ornate/luxury), `280×280` (ultimate)

## Running the Parameterized Processor

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".agents/skills/asset-pipeline/scripts/run_asset_pipeline.ps1" `
  -Mode sprite `
  -InputPath "C:\path\to\raw.png" `
  -OutputRes "res://assets/sprites/monster_slime.png" `
  -Size 256
```

Optional flags:
- `-Mode`: `bg`, `sprite`, `attack`, or `chest_variants`
- `-ProtectUV`: normalized `x,y,w,h` box to shield eyes/teeth from flood-fill cutout (e.g. `0.45,0.35,0.15,0.10`)
- `-SkipInnerHoles`: add this switch for cut-in portraits or chests to avoid punching out bright interiors.
