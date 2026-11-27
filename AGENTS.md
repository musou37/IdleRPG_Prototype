# Project Rules & AI Collaboration Guide (IdleRPG_Prototype)

## 1. 單一事實來源（Single Source of Truth）

開啟新對話、接手開發或規劃新系統時，請優先參考以下文件：
- **架構與資料規格**：[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)（目錄邊界、Signal 流向、屬性與存檔 JSON Schema、擴充檢查清單）
- **跨電腦開發記憶**：[`PROGRESS.md`](PROGRESS.md)（最新進度、設計決策與待辦事項）
- **美術替換與尺寸表**：[`assets/README_美術替換說明.md`](assets/README_美術替換說明.md)

## 2. 核心開發原則：玩法驗證優先 (Gameplay First, No Premature Art)

- **製作新功能時，預設先不要生成美術圖素（AI 生圖 / 外部 PNG 素材）**。
- 請優先使用**程式原生幾何繪圖（`_draw`）、色塊、Emoji 或現有 UI 元件**快速實作並驗證玩法與數值機制。
- 只有在玩法確認定案，且**使用者明確要求製作或替換美術圖素**時，才進行美術素材生成與整合（並使用 `asset-pipeline` Skill 進行去背與標準化裁切）。

## 3. 專案快捷指令與 Skills（`.agents/skills/`）

當使用者輸入以下簡短指令時，請直接依對應 Skill 的 `SKILL.md` 與確定性腳本執行，無須再次詢問確認：

| 使用者指令 / 意圖 | 對應 Skill | 說明 |
| :--- | :--- | :--- |
| 「上傳」/「備份」/ `/push` | [`push`](.agents/skills/push/SKILL.md) | 更新 `PROGRESS.md`、自動提交並推送至 GitHub |
| 「下載」/「同步」/ `/pull` | [`pull`](.agents/skills/pull/SKILL.md) | 拉取最新進度、重建 Godot 類別快取並摘要 `PROGRESS.md` |
| 「執行」/「啟動」/「跑遊戲」/ `/run` | [`run`](.agents/skills/run/SKILL.md) | 在背景啟動 Godot 執行遊戲 |
| 「驗證」/「檢查」/ `/verify` | [`verify`](.agents/skills/verify/SKILL.md) | Headless 驗證腳本語法、資源一致性與核心公式冒煙測試 |
| 處理或替換正式美術素材 | [`asset-pipeline`](.agents/skills/asset-pipeline/SKILL.md) | 依專案標準尺寸進行去背、裁切與轉檔 |
