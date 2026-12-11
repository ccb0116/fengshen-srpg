extends RefCounted
## 被動效果（專屬法寶、光環等）。效果種類由 passives.csv 的「效果」欄決定：
##   aura_atk           ：範圍內友軍武力 +數值（含自己＝1 時自己也算）
##   aura_damage_taken  ：範圍內友軍受到的傷害 ×數值
##   def_if_not_moved   ：本回合沒移動時防禦 +數值
## 新增同類型的被動只要在 CSV 加一列；需要新的效果種類時才改這個檔。

const DB = preload("res://data/db.gd")


## 是否有任一單位的這個被動影響到 u
static func _aura_reaches(b, u, pid: String, p: Dictionary) -> bool:
	for o in b.units:
		if not o.alive or not o.has_passive(pid):
			continue
		if o == u:
			if p["include_self"]:
				return true
			continue
		if b.is_friendly(u, o) and b.dist(o.pos, u.pos) <= p["radius"]:
			return true
	return false


static func effective_atk(b, u) -> int:
	var a: int = u.atk
	for pid in DB.PASSIVES:
		var p: Dictionary = DB.PASSIVES[pid]
		if p["effect"] == "aura_atk" and _aura_reaches(b, u, pid, p):
			a += int(p["value"])
	return a


static func effective_def(b, u) -> int:
	var d: int = u.def
	for pid in u.passives:
		var p: Dictionary = DB.PASSIVES[pid]
		if p["effect"] == "def_if_not_moved" and not u.moved_this_turn:
			d += int(p["value"])
	return d


## 受到傷害的倍率（地形減傷 × 光環）
static func damage_taken_mult(b, u) -> float:
	var m := 1.0 - float(b.terrain_at(u.pos)["def"])
	for pid in DB.PASSIVES:
		var p: Dictionary = DB.PASSIVES[pid]
		if p["effect"] == "aura_damage_taken" and _aura_reaches(b, u, pid, p):
			m *= float(p["value"])
	return m
