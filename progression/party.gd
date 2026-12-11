extends RefCounted
## 隊伍：跨關卡保留的角色資料（目前是等級、經驗與能力）。
## 之後的裝備、升階、殉難／救援狀態也放在這裡。

var roster := {}


func reset() -> void:
	roster = {}


## 過關後記錄我軍角色的成長
func record_battle(b) -> void:
	roster = b.roster_snapshot(roster)
