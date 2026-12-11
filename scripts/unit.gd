extends RefCounted
## 戰場上的一個單位（角色、敵兵或平民）。

const GameData = preload("res://scripts/game_data.gd")

const STAT_KEYS := ["hp", "mp", "atk", "mag", "def", "spd", "luk"]

var id := ""
var name := ""
var short := ""
var cls := ""
var side := "enemy"
var lv := 1
var xp := 0
var exp_value := 10
var max_hp := 1
var hp := 1
var max_mp := 0
var mp := 0
var atk := 0
var mag := 0
var def := 0
var spd := 0
var luk := 0
var growth := {}
var spells: Array = []
var treasures: Array = []
var passives: Array = []
var tags: Array = []
var pos := Vector2i.ZERO
var acted := false
var moved_this_turn := false
var ai := "aggressive"   # aggressive（主動進攻）/ hold（只在能打到時才出手）/ idle（不動）
var disguised := false
var disguise_name := "宮女"
var is_lord := false
var alive := true
var retreated := false


static func create(unit_id: String, d: Dictionary, unit_side: String, level := 1):
	var u = load("res://scripts/unit.gd").new()
	u.id = unit_id
	u.name = d.get("name", unit_id)
	u.short = d.get("short", u.name.substr(0, 1))
	u.cls = d.get("cls", "步將")
	u.side = unit_side
	u.max_hp = d.get("hp", 10)
	u.max_mp = d.get("mp", 0)
	u.atk = d.get("atk", 0)
	u.mag = d.get("mag", 0)
	u.def = d.get("def", 0)
	u.spd = d.get("spd", 0)
	u.luk = d.get("luk", 0)
	u.growth = d.get("growth", {})
	u.spells = d.get("spells", []).duplicate()
	u.treasures = d.get("treasures", []).duplicate()
	u.passives = d.get("passives", []).duplicate()
	u.tags = d.get("tags", []).duplicate()
	u.is_lord = d.get("lord", false)
	u.exp_value = d.get("exp", 10)
	u.lv = level
	u.hp = u.max_hp
	u.mp = u.max_mp
	return u


func display_name() -> String:
	return disguise_name if disguised else name


func shown_side() -> String:
	return "npc" if disguised else side


func move_points() -> int:
	return GameData.CLASSES[cls]["move"]


func move_type() -> String:
	return GameData.CLASSES[cls]["move_type"]


func atk_range() -> Array:
	return GameData.CLASSES[cls]["range"]


func can_attack() -> bool:
	return atk_range()[1] > 0


func has_passive(p: String) -> bool:
	return passives.has(p)


## 存到隊伍名冊（跨關保留等級與能力）
func to_roster() -> Dictionary:
	return {"lv": lv, "xp": xp, "max_hp": max_hp, "max_mp": max_mp, "atk": atk, "mag": mag, "def": def, "spd": spd, "luk": luk}


func apply_roster(r: Dictionary) -> void:
	lv = r.get("lv", lv)
	xp = r.get("xp", xp)
	max_hp = r.get("max_hp", max_hp)
	max_mp = r.get("max_mp", max_mp)
	atk = r.get("atk", atk)
	mag = r.get("mag", mag)
	def = r.get("def", def)
	spd = r.get("spd", spd)
	luk = r.get("luk", luk)
	hp = max_hp
	mp = max_mp


## 獲得經驗；滿 100 升級。回傳要顯示的訊息。
func gain_exp(amount: int) -> Array:
	var msgs: Array = []
	if side != "player" or amount <= 0:
		return msgs
	xp += amount
	msgs.append("%s 獲得經驗 %d" % [name, amount])
	while xp >= 100:
		xp -= 100
		lv += 1
		max_hp += growth.get("hp", 2)
		hp += growth.get("hp", 2)
		max_mp += growth.get("mp", 0)
		mp += growth.get("mp", 0)
		atk += growth.get("atk", 1)
		mag += growth.get("mag", 1)
		def += growth.get("def", 1)
		spd += growth.get("spd", 1)
		luk += growth.get("luk", 1)
		msgs.append("%s 升到 Lv %d！" % [name, lv])
	return msgs
