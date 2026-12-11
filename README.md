# 封神榜戰棋（原型）

以《封神演義》為題材、主角姜子牙的原創網格戰棋遊戲。目前為第一章前兩關的可玩原型，全部以色塊與文字繪製。

## 直接遊玩（Windows）

執行 `FengshenSRPG.exe` 即可。第一次執行時 Windows 可能跳出「已保護您的電腦」，按「其他資訊 → 仍要執行」。

操作：左鍵選擇／確定，右鍵或 Esc 取消，空白鍵推進對話，F 切換電腦行動加速。

## 目前內容

- 第 1 關 朝歌除妖：教學關，用「照妖」找出偽裝成宮女的琵琶精。
- 第 2 關 伐崇城：攻城戰，第 5 回合崇黑虎倒戈；姬發撤退即失敗。
- 已實作規則：地形移動消耗與減傷、能反擊就反擊（法術與法寶技不會被反擊）、各自 MP、法寶技、被動（杏黃旗、仁德、堅守）、經驗與升級、跨關保留等級、劇情事件、勝敗條件。
- 尚未實作：營地、商店、存檔、兵種升階、裝備、救援與遺寶、封神榜點數。

## 用 Godot 開啟與修改

1. 到 https://godotengine.org 下載 Godot 4.6（標準版，免安裝）。
2. 開啟 Godot → 匯入 → 選這個資料夾的 `project.godot`。
3. 按右上角 ▶ 執行。

匯出 exe：專案 → 匯出 → Windows Desktop（第一次需依提示下載匯出範本）→ 匯出專案。

## 檔案說明

改數值或劇情不用碰程式：`data/tables/` 的表格可以直接用 Excel 開（存檔時選 CSV UTF-8），劇情是 `data/story/` 裡的純文字。

| 檔案 | 內容 |
| --- | --- |
| `data/tables/*.csv` | 數值表：地形、兵種、法術與法寶技、被動、道具、角色、敵兵 |
| `data/stages/*.json` | 關卡：地圖、出場配置、勝敗條件、事件；`stage_list.txt` 決定關卡順序 |
| `data/story/*.txt` | 劇情台詞（每行「說話者：台詞」，用 `[段落名]` 分段，關卡事件引用段落名） |
| `data/db.gd` | 讀取上面的資料檔 |
| `core/` | 戰鬥規則：`battle_state.gd`（總管）、`movement.gd`、`combat.gd`、`effects.gd`（法術道具）、`passives.gd`、`events.gd`、`unit.gd`、`ai.gd` |
| `progression/party.gd` | 隊伍：跨關卡保留的角色成長 |
| `flow/game_flow.gd` | 關卡順序與目前進度 |
| `ui/main_screen.gd` | 主畫面狀態與操作 |
| `ui/battle/`、`ui/screens.gd`、`ui/draw_kit.gd` | 繪圖：地圖、右側面板、行動選單、對話框、標題與結算畫面 |
| `tests/run_tests.gd` | 規則測試與電腦對電腦模擬：`godot --headless --path . -s tests/run_tests.gd` |
