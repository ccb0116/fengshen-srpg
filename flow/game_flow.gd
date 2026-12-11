extends RefCounted
## 遊戲流程：關卡順序、目前進行到哪一關、隊伍資料。
## 畫面切換的時機由 ui/main_screen.gd 決定，這裡只管「接下來是哪一關」。

const DB = preload("res://data/db.gd")
const BattleState = preload("res://core/battle_state.gd")
const Party = preload("res://progression/party.gd")

var stage_ids: Array = []
var index := 0
var party = Party.new()


func _init() -> void:
	DB.ensure()
	stage_ids = DB.stage_ids()


func new_game(start_index := 0) -> void:
	party.reset()
	index = start_index


func create_battle():
	return BattleState.new(DB.stage(stage_ids[index]), party.roster)


func complete_stage(b) -> void:
	party.record_battle(b)


func has_next() -> bool:
	return index + 1 < stage_ids.size()


func advance() -> void:
	index += 1
