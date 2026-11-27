# 🎨 美術素材替換指南（支援熱插拔與自動備案）

本專案採用**「漸進混搭 + 自動備案」**架構（由 [`scripts/utils/AssetLoader.gd`](../scripts/utils/AssetLoader.gd) 負責管理）：
- **自動偵測與免編輯器載入**：開發環境下將 `.png` 圖檔覆蓋放入對應資料夾，重新啟動遊戲即自動生效；匯出版本（Web / `.exe`）則自動從 `.pck` 讀取。
- **安全備案機制（Fallback）**：若特定圖片不存在，或在除錯工具列切換 **「🎨 美術: 正式圖素 / 原生備案」**，系統將自動退回程式原生幾何繪圖，絕不破圖或報錯。
- **自動化去背裁切**：可使用 `.agents/skills/asset-pipeline/` 內的參數化工具進行標準化去背與縮放。

---

## 📁 資料夾結構、標準檔名與實際尺寸對照表

### 1. `assets/cutin/`（BOSS RUSH 大絕招切入立繪）
| 檔案名稱 | 標準輸出尺寸 | 狀態 | 說明 |
| :--- | :--- | :--- | :--- |
| `hero_cutin.png` | `440 × 440` (去背 PNG) | 已實裝 | BOSS RUSH 啟動時從畫面左側切入的勇者特寫大頭像。速度線、暗轉與右側 `BOSS RUSH!!!` 字樣由程式疊加。 |

### 2. `assets/backgrounds/`（戰鬥舞台背景）
| 檔案名稱 | 標準輸出尺寸 | 狀態 | 說明 |
| :--- | :--- | :--- | :--- |
| `bg_normal.png` | `720 × 310` | 已實裝 | 一般無盡討伐戰鬥舞台背景（下方約 25% 為角色站立地面）。 |
| `bg_boss_rush.png` | `720 × 310` | 已實裝 | BOSS RUSH 狂熱模式自動切換的戰鬥背景。 |

### 3. `assets/sprites/`（勇者、怪物、攻擊動作與寶箱）
> 角色與怪物支援待機/攻擊動作切換、攻擊衝刺位移、受擊閃白與復活魔法陣特效。

| 檔案名稱 | 標準輸出尺寸 | 狀態 | 說明 |
| :--- | :--- | :--- | :--- |
| `hero.png` | `256 × 256` (去背 PNG) | 已實裝 | 勇者待機圖（面向右方）。 |
| `hero_attack.png` | `280 × 280` (去背 PNG) | 已實裝 | 勇者攻擊揮砍動作（含武器拖曳刀光，面向右方）。 |
| `monster_normal.png` | `256 × 256` (去背 PNG) | 已實裝 | 一般怪物通用待機圖（面向左方）。 |
| `monster_normal_attack.png` | `280 × 280` (去背 PNG) | 已實裝 | 一般怪物通用攻擊動作（面向左方）。 |
| `monster_boss.png` | `280 × 280` (去背 PNG) | 已實裝 | 菁英怪 / BOSS 通用待機圖（面向左方）。 |
| `monster_boss_attack.png` | `300 × 300` (去背 PNG) | 已實裝 | 菁英怪 / BOSS 通用攻擊動作（面向左方）。 |
| `chest_ornate_closed.png` / `chest_ornate.png` | `260 × 260` (去背 PNG) | 已實裝 | BOSS RUSH 結算「華麗寶箱」（3~5 殺）關閉 / 開啟狀態。 |
| `chest_luxury_closed.png` / `chest_luxury.png` | `260 × 260` (去背 PNG) | 已實裝 | BOSS RUSH 結算「奢華寶箱」（6~9 殺）關閉 / 開啟狀態。 |
| `chest_ultimate_closed.png` / `chest_ultimate.png` | `280 × 280` (去背 PNG) | 已實裝 | BOSS RUSH 結算「究極寶箱」（10 殺以上）關閉 / 開啟狀態。 |
| *(選配專屬怪物)*<br>`monster_<sprite_key>.png`<br>`monster_<sprite_key>_attack.png` | `256 × 256` ~ `300 × 300` | 選配 | 對應 `GameManager.MONSTER_CATALOG` 中的 `sprite_key`：目前包含 `slime`、`goblin`、`skeleton`、`wolf`、`gargoyle`。放入後會自動優先套用，未放入則退回通用怪物圖。 |

### 4. `assets/icons/`（裝備與技能圖示）
> 品階底色、神話彩虹流光框、`▲/▼` 戰力比較角標、`+N` 強化等級與噴裝光柱，皆由程式自動疊加。

| 檔案名稱 | 標準輸出尺寸 | 狀態 | 說明 |
| :--- | :--- | :--- | :--- |
| `equip_weapon.png` | `128 × 128` (去背 PNG) | 已實裝 | 武器部位圖示（裝備槽、背包、掉落物共用）。 |
| `equip_armor.png` | `128 × 128` (去背 PNG) | 已實裝 | 裝甲部位圖示。 |
| `equip_shield.png` | `128 × 128` (去背 PNG) | 已實裝 | 盾牌部位圖示。 |
| *(選配技能圖示)*<br>`skill_reckless.png`<br>`skill_lethal.png`<br>`skill_first_aid.png`<br>`skill_block.png`<br>`skill_sword_mastery.png`<br>`skill_wind_blessing.png` | `128 × 128` (去背 PNG) | 選配 | 6 大技能圖示（若放入則取代 `IconSlot` 的程式幾何圖示）。 |
