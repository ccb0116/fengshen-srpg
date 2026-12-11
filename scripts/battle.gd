extends RefCounted
## 戰鬥規則核心：地圖、移動範圍、攻擊與反擊、法術、法寶技、事件、勝敗判定。
## 不含任何畫面程式，方便在無畫面環境下測試。

const GameData = preload("res://scripts/game_data.gd")
const Unit = preload("res://scripts/unit.gd")

const PHASE_ORDER := ["player", "guest", "enemy"]

var stage: Dictionary
var rows: Array = []
var width := 0
var height := 0
var units: Array = []
var turn := 1
var phase := "player"
var log_lines: Array = []
var pending_dialogue: Array = []
var fired := {}
var result := ""          # "" / "win" / "lose"
var result_reason := ""
var items := {}
var rng := RandomNumberGenerator.new()


func _init(stage_def: Dictionary, roster: Dictionary, seed_value := 0) -> void:
	stage = stage_def
	rows = stage_def["map"]
	height = rows.size()
	width = rows[0].length()
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	items = stage_def.get("items", {}).duplicate()
	for p in stage_def.get("party", []):
		var cid: String = p["id"]
		var u = Unit.create(cid, GameData.CHARACTERS[cid], "player", 1)
		if roster.has(cid):
			u.apply_roster(roster[cid])
		u.pos = p["pos"]
		units.append(u)
	for spec in stage_def.get("units", []):
		_spawn(spec)


func _spawn(spec: Dictionary):
	var tpl: Dictionary = GameData.TEMPLATES[spec["tpl"]]
	var u = Unit.create(spec.get("id", spec["tpl"] + str(units.size())), tpl, spec.get("side", "enemy"), spec.get("lv", 1))
	if spec.has("name"):
		u.name = spec["name"]
	u.ai = spec.get("ai", "aggressive")
	u.disguised = spec.get("disguised", false)
	var p: Vector2i = spec["pos"]
	if unit_at(p) != null:
		p = nearest_free(p, u)
	u.pos = p
	units.append(u)
	return u


# ---------------------------------------------------------------- 地圖查詢

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func terrain_key(p: Vector2i) -> String:
	return rows[p.y][p.x]


func terrain_at(p: Vector2i) -> Dictionary:
	return GameData.TERRAIN[terrain_key(p)]


func unit_at(p: Vector2i):
	for u in units:
		if u.alive and u.pos == p:
			return u
	return null


func get_unit(uid: String):
	for u in units:
		if u.id == uid:
			return u
	return null


func living(side: String) -> Array:
	var out: Array = []
	for u in units:
		if u.alive and u.side == side:
			out.append(u)
	return out


func move_cost(u, p: Vector2i) -> int:
	return terrain_at(p)["cost"][u.move_type()]


static func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func nearest_free(p: Vector2i, u) -> Vector2i:
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var q := p + Vector2i(dx, dy)
				if absi(dx) + absi(dy) != r or not in_bounds(q):
					continue
				if unit_at(q) == null and move_cost(u, q) < GameData.IMPASSABLE:
					return q
	return p


# ---------------------------------------------------------------- 陣營關係

static func _camp(side: String) -> String:
	if side == "player" or side == "guest":
		return "west"
	if side == "enemy":
		return "east"
	return "none"


func is_hostile(a, b) -> bool:
	if a.disguised or b.disguised:
		return false
	var ca := _camp(a.side)
	var cb := _camp(b.side)
	return ca != "none" and cb != "none" and ca != cb


func is_friendly(a, b) -> bool:
	if a.disguised or b.disguised:
		return a == b
	var ca := _camp(a.side)
	return ca != "none" and ca == _camp(b.side)


# ---------------------------------------------------------------- 移動

## 回傳 {Vector2i: 已用移動力}，只含能停留的格子（含原地）。
func reachable(u) -> Dictionary:
	var best := {u.pos: 0}
	var frontier: Array = [u.pos]
	var budget: int = u.move_points()
	while not frontier.is_empty():
		# 取出成本最低的格子（地圖很小，線性搜尋即可）
		var bi := 0
		for i in range(1, frontier.size()):
			if best[frontier[i]] < best[frontier[bi]]:
				bi = i
		var cur: Vector2i = frontier[bi]
		frontier.remove_at(bi)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = cur + d
			if not in_bounds(n):
				continue
			var c := move_cost(u, n)
			if c >= GameData.IMPASSABLE:
				continue
			var occ = unit_at(n)
			if occ != null and occ != u and not is_friendly(u, occ):
				continue
			var total: int = best[cur] + c
			if total > budget:
				continue
			if not best.has(n) or total < best[n]:
				best[n] = total
				if not frontier.has(n):
					frontier.append(n)
	var out := {}
	for p in best:
		var occ = unit_at(p)
		if occ == null or occ == u:
			out[p] = best[p]
	return out


func move_unit(u, p: Vector2i) -> void:
	if p != u.pos:
		u.moved_this_turn = true
	u.pos = p
	_fire("enter", {"unit": u})


# ---------------------------------------------------------------- 範圍與目標

func tiles_in_range(from: Vector2i, r: Array) -> Array:
	var out: Array = []
	for dx in range(-r[1], r[1] + 1):
		for dy in range(-r[1], r[1] + 1):
			var d := absi(dx) + absi(dy)
			var q := from + Vector2i(dx, dy)
			if d >= r[0] and d <= r[1] and in_bounds(q):
				out.append(q)
	return out


func attack_targets(u, from: Vector2i) -> Array:
	var out: Array = []
	if not u.can_attack():
		return out
	for q in tiles_in_range(from, u.atk_range()):
		var t = unit_at(q)
		if t != null and is_hostile(u, t):
			out.append(t)
	return out


func skill_usable(u, sid: String) -> bool:
	var s: Dictionary = GameData.SKILLS[sid]
	return u.mp >= s["mp"] and u.hp > s["hp"]


func skill_targets(u, sid: String, from: Vector2i) -> Array:
	var s: Dictionary = GameData.SKILLS[sid]
	var out: Array = []
	for q in tiles_in_range(from, s["range"]):
		var t = unit_at(q)
		if t == null:
			continue
		match s["target"]:
			"enemy":
				if is_hostile(u, t):
					out.append(t)
			"ally":
				if is_friendly(u, t) and t.hp < t.max_hp:
					out.append(t)
			"any":
				if t != u:
					out.append(t)
	return out


func item_targets(u, iid: String) -> Array:
	var it: Dictionary = GameData.ITEMS[iid]
	var out: Array = []
	for q in tiles_in_range(u.pos, it["range"]):
		var t = unit_at(q)
		if t != null and is_friendly(u, t) and t.hp < t.max_hp:
			out.append(t)
	return out


# ---------------------------------------------------------------- 能力計算（含被動）

func effective_atk(u) -> int:
	var a: int = u.atk
	for o in units:
		if o.alive and o != u and o.has_passive("rende") and is_friendly(u, o) and dist(o.pos, u.pos) <= 2:
			a += 2
			break
	if u.has_passive("rende"):
		a += 2
	return a


func effective_def(u) -> int:
	var d: int = u.def
	if u.has_passive("jianshou") and not u.moved_this_turn:
		d += 4
	return d


## 受到傷害的倍率（地形減傷、杏黃旗）
func damage_taken_mult(u) -> float:
	var m := 1.0 - float(terrain_at(u.pos)["def"])
	for o in units:
		if o.alive and o != u and o.has_passive("xinghuang") and is_friendly(u, o) and dist(o.pos, u.pos) == 1:
			m *= 0.8
			break
	return m


func phys_preview(a, d) -> Dictionary:
	var raw := effective_atk(a) * 1.5 - effective_def(d)
	var dmg := maxi(1, roundi(maxf(raw, 1.0) * damage_taken_mult(d)))
	var hit := clampi(85 + (a.spd - d.spd) * 3 - int(terrain_at(d.pos)["avoid"]), 20, 100)
	var crit := clampi(a.luk / 2, 0, 50)
	return {"dmg": dmg, "hit": hit, "crit": crit}


func skill_amount(a, d, sid: String) -> int:
	var s: Dictionary = GameData.SKILLS[sid]
	match s["effect"]:
		"damage":
			var raw: float
			if s["kind"] == "treasure":
				raw = s["power"] + effective_atk(a) + a.mag * 0.5 - effective_def(d) * 0.5
			else:
				raw = s["power"] + a.mag - d.mag * 0.5
			for tg in s.get("bonus_tags", []):
				if d.tags.has(tg):
					raw *= s.get("bonus", 1.0)
					break
			return maxi(1, roundi(maxf(raw, 1.0) * damage_taken_mult(d)))
		"heal":
			return s["power"] + a.mag
	return 0


func can_counter(defender, attacker) -> bool:
	if not defender.alive or not attacker.alive or not defender.can_attack():
		return false
	if not is_hostile(defender, attacker):
		return false
	var r: Array = defender.atk_range()
	var d := dist(defender.pos, attacker.pos)
	return d >= r[0] and d <= r[1]


# ---------------------------------------------------------------- 行動

func add_log(msg: String) -> void:
	log_lines.append(msg)
	if log_lines.size() > 60:
		log_lines.pop_front()


func _strike(a, d) -> void:
	var pv := phys_preview(a, d)
	if rng.randi_range(1, 100) > pv["hit"]:
		add_log("%s 攻擊 %s，被閃開了" % [a.name, d.display_name()])
		return
	var dmg: int = pv["dmg"]
	var crit: bool = rng.randi_range(1, 100) <= pv["crit"]
	if crit:
		dmg = roundi(dmg * 1.5)
	d.hp = maxi(0, d.hp - dmg)
	add_log("%s 攻擊 %s，造成 %d 傷害%s" % [a.name, d.display_name(), dmg, "（爆擊！）" if crit else ""])
	_grant_exp(a, d, d.hp == 0)
	if d.hp == 0:
		_defeat(d)


func do_attack(a, d) -> void:
	_strike(a, d)
	if result == "" and can_counter(d, a):
		add_log("%s 反擊！" % d.name)
		_strike(d, a)
	finish_action(a)


func do_skill(a, sid: String, t) -> void:
	var s: Dictionary = GameData.SKILLS[sid]
	a.mp -= s["mp"]
	a.hp = maxi(1, a.hp - s["hp"])
	match s["effect"]:
		"damage":
			var dmg := skill_amount(a, t, sid)
			t.hp = maxi(0, t.hp - dmg)
			add_log("%s 使用%s，對 %s 造成 %d 傷害" % [a.name, s["name"], t.display_name(), dmg])
			_grant_exp(a, t, t.hp == 0)
			if t.hp == 0:
				_defeat(t)
		"heal":
			var amt := mini(skill_amount(a, t, sid), t.max_hp - t.hp)
			t.hp += amt
			add_log("%s 使用%s，%s 回復 %d HP" % [a.name, s["name"], t.name, amt])
			_log_all(a.gain_exp(10))
		"reveal":
			if t.disguised:
				t.disguised = false
				add_log("%s 使用%s——%s 現出原形！" % [a.name, s["name"], t.name])
				_log_all(a.gain_exp(15))
				_fire("revealed", {"unit": t})
			else:
				add_log("%s 使用%s：這位%s只是普通人" % [a.name, s["name"], t.display_name()])
	finish_action(a)


func use_item(a, iid: String, t) -> void:
	var it: Dictionary = GameData.ITEMS[iid]
	items[iid] = items.get(iid, 0) - 1
	if items[iid] <= 0:
		items.erase(iid)
	var amt := mini(int(it["heal"]), t.max_hp - t.hp)
	t.hp += amt
	add_log("%s 使用%s，%s 回復 %d HP" % [a.name, it["name"], t.name, amt])
	finish_action(a)


func wait(u) -> void:
	finish_action(u)


func finish_action(u) -> void:
	u.acted = true
	check_result()


func reveal(uid: String) -> void:
	var u = get_unit(uid)
	if u != null and u.alive and u.disguised:
		u.disguised = false
		add_log("%s 現出原形！" % u.name)
		_fire("revealed", {"unit": u})


func _grant_exp(a, d, killed: bool) -> void:
	if a.side != "player":
		return
	var amt: int = 8 + (d.lv - a.lv) * 3
	if killed:
		amt = amt * 2 + int(d.exp_value)
	_log_all(a.gain_exp(maxi(1, amt)))


func _log_all(msgs: Array) -> void:
	for m in msgs:
		add_log(m)


func _defeat(u) -> void:
	u.alive = false
	if u.side == "player":
		u.retreated = true
		add_log("%s 撤退了" % u.name)
	else:
		add_log("%s 被擊敗" % u.name)
	_fire("defeated", {"unit": u})


# ---------------------------------------------------------------- 回合

## 開始某一方的行動階段：重置行動、地形回復、觸發事件。
func start_phase(side: String) -> void:
	phase = side
	for u in units:
		if u.alive and u.side == side:
			u.acted = false
			u.moved_this_turn = false
			var heal: float = terrain_at(u.pos)["heal"]
			if heal > 0.0 and u.hp < u.max_hp:
				var amt := mini(maxi(1, roundi(u.max_hp * heal)), u.max_hp - u.hp)
				u.hp += amt
				add_log("%s 在%s休整，回復 %d HP" % [u.name, terrain_at(u.pos)["name"], amt])
	if side == "player":
		add_log("—— 第 %d 回合 ——" % turn)
	_fire("turn_start", {"side": side})
	check_result()


## 進入下一個階段；回傳新的階段名稱。
func next_phase() -> String:
	var idx := PHASE_ORDER.find(phase)
	var nxt: String
	if idx == PHASE_ORDER.size() - 1:
		turn += 1
		nxt = "player"
		var limit: int = stage.get("turn_limit", 0)
		if limit > 0 and turn > limit:
			result = "lose"
			result_reason = "超過回合上限"
			return nxt
	else:
		nxt = PHASE_ORDER[idx + 1]
	start_phase(nxt)
	return nxt


func all_acted(side: String) -> bool:
	for u in living(side):
		if not u.acted:
			return false
	return true


# ---------------------------------------------------------------- 事件與勝敗

func _matches(trig: Dictionary, kind: String, data: Dictionary) -> bool:
	if trig["type"] != kind:
		return false
	match kind:
		"turn_start":
			return trig.get("turn", turn) == turn and trig.get("side", "player") == data["side"]
		"defeated", "revealed":
			return trig["id"] == data["unit"].id
		"enter":
			var u = data["unit"]
			if trig.has("side") and u.side != trig["side"]:
				return false
			return trig["tile"] == u.pos
	return false


func _fire(kind: String, data: Dictionary) -> void:
	var events: Array = stage.get("events", [])
	for i in events.size():
		var ev: Dictionary = events[i]
		if fired.has(i) and not ev.get("repeat", false):
			continue
		if _matches(ev["trigger"], kind, data):
			fired[i] = true
			run_actions(ev["actions"])


func run_actions(actions: Array) -> void:
	for act in actions:
		if act.has("dialogue"):
			pending_dialogue.append_array(act["dialogue"])
		if act.has("log"):
			add_log(act["log"])
		if act.has("reveal"):
			reveal(act["reveal"])
		if act.has("spawn"):
			for spec in act["spawn"]:
				_spawn(spec)
		if act.has("set_side"):
			var u = get_unit(act["set_side"]["id"])
			if u != null:
				u.side = act["set_side"]["side"]
				u.acted = true
		if act.has("set_ai"):
			var u2 = get_unit(act["set_ai"]["id"])
			if u2 != null:
				u2.ai = act["set_ai"]["ai"]
		if act.has("win"):
			result = "win"
			result_reason = act["win"]


func check_result() -> void:
	if result != "":
		return
	for c in stage.get("lose", []):
		if c["type"] == "lost":
			var u = get_unit(c["id"])
			if u != null and not u.alive:
				result = "lose"
				result_reason = "%s 撤退" % u.name
				return
	if living("player").is_empty():
		result = "lose"
		result_reason = "我軍全員撤退"
		return
	for c in stage.get("win", []):
		match c["type"]:
			"defeat":
				var t = get_unit(c["id"])
				if t != null and not t.alive:
					result = "win"
					result_reason = "擊敗 %s" % t.name
					return
			"defeat_all":
				if living("enemy").is_empty():
					result = "win"
					result_reason = "殲滅所有敵軍"
					return
			"reach":
				var o = unit_at(c["tile"])
				if o != null and o.side == "player":
					result = "win"
					result_reason = "%s 攻佔%s" % [o.name, terrain_at(c["tile"])["name"]]
					return


func roster_snapshot(roster: Dictionary) -> Dictionary:
	var out := roster.duplicate(true)
	for u in units:
		if u.side == "player" and GameData.CHARACTERS.has(u.id):
			out[u.id] = u.to_roster()
	return out
