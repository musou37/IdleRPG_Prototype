# IdleRPG_Prototype 架構藍圖與開發規格 (Single Source of Truth)

> 本文件為專案的**架構與資料規格單一事實來源 (SSOT)**。任何新對話或新功能開發前，請優先閱讀本文件與 [`PROGRESS.md`](../PROGRESS.md)。

---

## 1. 專案概覽與技術棧

- **引擎**：Godot 4.7.2 (`GL Compatibility` 渲染器，支援桌面與 Web 單執行緒匯出)
- **解析度**：`720 × 1080`（直向 `canvas_items` + `keep` 縮放）
- **主場景**：`res://scenes/Main.tscn`
- **全域 Autoload**：`GameManager` (`res://scripts/autoload/GameManager.gd`)
- **核心開發原則**：**玩法驗證優先**（先用 `_draw` 幾何繪圖與現有 UI 驗證玩法，除非明確要求否則不先生成美術素材）。

---

## 2. 目錄結構與模組邊界

```text
c:\IdleRPG_Prototype\
├── AGENTS.md                        # AI 協作規則與文件索引
├── PROGRESS.md                      # 跨電腦開發記憶、進度與待辦交接
├── docs/
│   └── ARCHITECTURE.md              # 本文件（架構、Schema、擴充檢查清單）
├── .agents/skills/                  # AI 可重用技能（精簡 SKILL.md + scripts/）
│   ├── pull/                        # Git 拉取 + 重建 Godot 快取
│   ├── push/                        # 更新 PROGRESS.md + Git 提交推送
│   ├── run/                         # 啟動 Godot 遊戲
│   ├── verify/                      # Headless 語法、資源與核心邏輯驗證
│   └── asset-pipeline/              # 美術規範與參數化去背裁切管線
├── assets/                          # 美術、字型與替換說明
│   ├── backgrounds/                 # 戰鬥背景 (720×310)
│   ├── cutin/                       # BOSS RUSH 大絕招立繪 (440×440)
│   ├── fonts/                       # 內嵌繁中 (NotoSansTC) + Emoji 字型
│   ├── icons/                       # 裝備與技能圖示 (128×128)
│   ├── sprites/                     # 角色、怪物、攻擊動作、寶箱 (256~300px)
│   └── README_美術替換說明.md        # 美術檔名與尺寸對照表
├── scenes/
│   └── Main.tscn                    # 唯一主場景（上方戰鬥區 + 下方頁籤面板）
└── scripts/
    ├── autoload/
    │   └── GameManager.gd           # 全域狀態、數值匯總、裝備/技能/RUSH/符文狀態機
    ├── resources/
    │   ├── EquipmentData.gd         # 裝備資料模型、主副屬性公式、序列化
    │   └── SkillData.gd             # 技能資料模型、公式、序列化
    ├── systems/
    │   ├── CombatSystem.gd          # 純戰鬥結算公式（閃避/暴擊/格檔/直傷/獎勵計算）
    │   └── SaveSystem.gd            # JSON 存讀檔與舊存檔遷移
    ├── utils/
    │   └── AssetLoader.gd           # 靜態工具類：熱載入 PNG + Fallback 切換
    ├── Main.gd                      # 主場景控制器（戰鬥計時、特效協調、UI 綁定）
    ├── BattleArena.gd               # 2D 戰鬥舞台繪製（背景、角色、攻擊刀光、復活陣）
    └── ui/                          # 獨立 UI 子元件
        ├── EquipmentPanelUI.gd      # 裝備槽、鍛造、背包網格（原地更新保留 Tooltip）
        ├── SkillTreePanelUI.gd      # 三大派系技能樹與戰鬥列冷卻圖示
        ├── IconSlot.gd              # 共用圖示格（品階框、彩虹光、▲/▼比較、CD遮罩）
        ├── DroppedItemFX.gd         # 噴裝拋物線與品階光芒演出
        ├── RuneResonanceUI.gd       # 遠古符文石共鳴祭壇與第三符文開獎演出
        ├── BossRushCutIn.gd         # 全螢幕暫停大絕招 Cut-In
        ├── RushChestCutIn.gd        # RUSH 結算寶箱二段式開箱 Cut-In
        └── DebugToolbarUI.gd        # 除錯工具列與戰鬥紀錄
```

### 模組依賴方向（嚴守單向依賴）
- `resources/`（`EquipmentData`、`SkillData`）→ 不依賴場景與 UI
- `utils/`（`AssetLoader`）→ 僅依賴 Godot 內建 API
- `systems/`（`CombatSystem`、`SaveSystem`）→ 僅依賴 `resources/`，不依賴場景節點
- `autoload/GameManager` → 管理資料與狀態，透過 **Signal** 通知 UI，不直接持有場景節點參考
- `Main.gd` & `ui/` → 監聽 `GameManager` Signal，呼叫 `GameManager` / `CombatSystem` 方法

---

## 3. 核心訊號流（Signals）

`GameManager` 對外廣播的所有訊號：
| 訊號名稱 | 參數 | 觸發時機 | 主要監聽者 |
| :--- | :--- | :--- | :--- |
| `stats_changed` | 無 | 升級、換裝、強化、學/重置技能、讀檔 | `Main._on_stats_changed` |
| `gold_changed` | `new_gold: int` | 獲得或消耗金幣 | `Main` 更新面板與按鈕狀態 |
| `exp_changed` | `current_exp, max_exp, level` | 獲得經驗或升級 | `Main` 更新經驗條與等級 |
| `equipment_changed` | 無 | 鍛造、強化、換裝、售出、掉落飛入背包 | `EquipmentPanelUI.refresh` |
| `skills_changed` | 無 | 升級技能、重置技能、獲得技能點 | `SkillTreePanelUI.refresh` |
| `combat_log_added` | `text: String` | 戰鬥、裝備、系統事件 | `DebugToolbarUI.append_log` |
| `boss_rush_started` | `duration: float` | 進入 BOSS RUSH FEVER | `Main._on_boss_rush_started` |
| `boss_rush_ended` | 無 | BOSS RUSH 倒數結束 | `Main._on_boss_rush_ended` |

---

## 4. 核心資料結構與存檔 Schema

### 4.1 戰鬥屬性清單（敵我共通）
| 屬性鍵名 (`type`) | 中文名稱 | 勇者初始值 | 怪物初始值 | 備註 |
| :--- | :--- | :--- | :--- | :--- |
| `hp` | 生命值 | `120` (+28/級) | 公式成長 | 裝甲主屬性 / 副屬性 |
| `atk` | 攻擊力 | `14` (+4/級) | 公式成長 | 武器主屬性 / 副屬性 |
| `def` | 防禦力 | `3` (+1/級) | `0` | 盾牌主屬性 / 副屬性 |
| `aspd` | 攻擊速度 | `1.0` /秒 | `1.0` /秒 | 技能 `wind_blessing` 加成 |
| `crit_rate` | 暴擊率 | `5%` | `0%` | 上限 `100%` |
| `crit_dmg` | 暴擊傷害 | `1.5x` | `1.0x` | 技能 `lethal` + 副屬性加成 |
| `combo_rate` | 連擊率 | `5%` | `5%` | 僅普攻觸發，連擊不遞迴，上限 `100%` |
| `direct_dmg` | 直接傷害 | `0` | `0` | 無視防禦與格檔，直接加至最終傷害 |
| `dodge_rate` | 迴避率 | `0%` | `0%` | 最優先判定，勇者上限 `95%` |

### 4.2 裝備與副屬性規則 (`EquipmentData`)
- **部位 (`SlotType`)**：`WEAPON (0)` 主屬 `atk`、`ARMOR (1)` 主屬 `hp`、`SHIELD (2)` 主屬 `def`。
- **品階 (`Rarity`)**：`WHITE (1)` ~ `RAINBOW (6)`，對應副屬性條數為 `rarity - 1`（`0` ~ `5` 條）。
- **成長規則**：僅主屬性隨強化等級 `level` 成長；副屬性固定不隨等級成長，優先從非主屬性的 `SUB_STAT_TYPES` 不重複抽取。

### 4.3 存檔 JSON Schema (`user://idle_rpg_save.json`)
```json
{
  "version": 1,
  "level": 1,
  "current_exp": 0,
  "gold": 50,
  "skill_points": 0,
  "kill_count": 0,
  "rune_resonance": 0.0,
  "use_rune_resonance_system": true,
  "equipped": { "0": { "...EquipmentData" }, "1": {}, "2": {} },
  "inventory": [ { "...EquipmentData" } ],
  "skills": [ { "id": "reckless", "level": 1, "points_spent": 0 } ]
}
```
> **向後相容原則**：新增存檔欄位時，讀取端必須使用 `.get("key", default_value)` 提供預設值，不得破壞舊版存檔。

---

## 5. 命名與程式碼規範

- **型別標註**：GDScript 函式參數、回傳值與類別成員一律加上明確型別（`: int`、`: float`、`: EquipmentData`、`-> void`）。
- **資源載入**：
  - 有宣告 `class_name` 的類別直接使用類別名稱實例化（如 `RuneResonanceUI.new()`），無須重複 `preload`。
  - 美術貼圖一律透過 `AssetLoader.get_texture()` / 專用 getter 載入，並保留 `null` 時的原生 `_draw()` 備案。
- **UI 更新原則**：戰鬥中會頻繁觸發更新的列表（如裝備與背包）應採「原地更新」，避免 `queue_free()` 重建導致滑鼠懸浮 Tooltip 中斷。
- **時間暫停與倍率**：Cut-In 演出使用 `CanvasLayer (layer = 100)` + `PROCESS_MODE_ALWAYS` + `get_tree().paused = true`，結束後依 `GameManager.is_boss_rush` 恢復 `Engine.time_scale`（`2.0` 或 `1.0`）。

---

## 6. 常見擴充檢查清單（改 A 必動清單）

### 新增一個戰鬥屬性
1. `scripts/resources/EquipmentData.gd`：加入 `SUB_STAT_TYPES`、getter、`_roll_single_sub_stat_value`、`get_power_score`、`_format_stat_line`、`get_summary_text`。
2. `scripts/autoload/GameManager.gd`：新增 `base_<stat>` 與 `get_total_<stat>()`。
3. `scripts/systems/CombatSystem.gd`：納入傷害/防禦結算公式。
4. `scripts/Main.gd`：更新角色 HUD 顯示字串與（若敵方也有）怪物屬性初始化。

### 新增一個技能
1. `scripts/resources/SkillData.gd`：視需要新增 `SkillType` 與 `get_display_desc()` 分支。
2. `scripts/autoload/GameManager.gd`：於 `_init_default_skills()` 註冊技能，若是被動技能則加入對應 `get_total_*()`。
3. `scripts/Main.gd`：若是主動技能，於 `_cast_active_skill()` 補上施放效果。
4. `scripts/utils/AssetLoader.gd` & `scripts/ui/IconSlot.gd`：補上貼圖常數與原生幾何圖示備案。

### 新增一種怪物
1. `scripts/autoload/GameManager.gd`：於 `MONSTER_CATALOG` 新增 `{name, color, sprite_key}`。
2. （選配）放入 `assets/sprites/monster_<sprite_key>.png`（及 `_attack.png`），`AssetLoader` 會自動依 `sprite_key` 偵測載入。
