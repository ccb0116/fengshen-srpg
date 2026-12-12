extends RefCounted
## 一場戰鬥的狀態：地圖、單位、回合、紀錄、勝負。
## 實際規則分散在 movement / combat / effects / passives / events 模組，這裡提供統一的入口，
## 讓畫面、AI、測試只需要認得這一個物件。

const DB = preload("res://data/db.gd")
const Unit = preload("res://core/unit.gd")
const Movement = preload("res://core/movement.gd")
const Combat = preload("res://core/combat.gd")
const Effects = preload("res://core/effects.gd")
const Passives = preload("res://core/passives.gd")
const Events = preload("res://core/events.gd")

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
## 給畫面播放演出用的紀錄（攻擊、法術、道具、擊敗），不影響規則；畫面播完會清空。
var fx: Array = []
var counter_strike := false


func _init(stage_def: Dictionary, roster: Dictionary, seed_value := 0) -> void:
	DB.ensure()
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
		var u = Unit.create(cid, DB.CHARACTERS[cid], "player", 1)
		if roster.has(cid):
			u.apply_roster(roster[cid])
		u.pos = p["pos"]
		units.append(u)
	for spec in stage_def.get("units", []):
		spawn(spec)


func spawn(spec: Dictionary):
	var tpl: Dictionary = DB.TEMPLATES[spec["tpl"]]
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


# ---------------------------------------------------------------- 地圖與單位查詢

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func terrain_key(p: Vector2i) -> String:
	return rows[p.y][p.x]


func terrain_at(p: Vector2i) -> Dictionary:
	return DB.TERRAIN[terrain_key(p)]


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


# ---------------------------------------------------------------- 移動（movement.gd）

static func dist(a: Vector2i, b: Vector2i) -> int:
	return Movement.dist(a, b)


func move_cost(u, p: Vector2i) -> int:
	return Movement.move_cost(self, u, p)


func nearest_free(p: Vector2i, u) -> Vector2i:
	return Movement.nearest_free(self, p, u)


func reachable(u) -> Dictionary:
	return Movement.reachable(self, u)


func tiles_in_range(from: Vector2i, r: Array) -> Array:
	return Movement.tiles_in_range(self, from, r)


func move_unit(u, p: Vector2i) -> void:
	if p != u.pos:
		u.moved_this_turn = true
	u.pos = p
	Events.fire(self, "enter", {"unit": u})


# ---------------------------------------------------------------- 能力（passives.gd）

func effective_atk(u) -> int:
	return Passives.effective_atk(self, u)


func effective_def(u) -> int:
	return Passives.effective_def(self, u)


func damage_taken_mult(u) -> float:
	return Passives.damage_taken_mult(self, u)


# ---------------------------------------------------------------- 戰鬥（combat.gd）

func attack_targets(u, from: Vector2i) -> Array:
	return Combat.attack_targets(self, u, from)


func phys_preview(a, d) -> Dictionary:
	return Combat.phys_preview(self, a, d)


func can_counter(defender, attacker) -> bool:
	return Combat.can_counter(self, defender, attacker)


func do_attack(a, d) -> void:
	Combat.do_attack(self, a, d)


# ---------------------------------------------------------------- 技能與道具（effects.gd）

func skill_usable(u, sid: String) -> bool:
	return Effects.skill_usable(self, u, sid)


func skill_targets(u, sid: String, from: Vector2i) -> Array:
	return Effects.skill_targets(self, u, sid, from)


func item_targets(u, iid: String) -> Array:
	return Effects.item_targets(self, u, iid)


func skill_amount(a, d, sid: String) -> int:
	return Effects.skill_amount(self, a, d, sid)


func do_skill(a, sid: String, t) -> void:
	Effects.do_skill(self, a, sid, t)


func use_item(a, iid: String, t) -> void:
	Effects.use_item(self, a, iid, t)


# ---------------------------------------------------------------- 共用行動

func add_log(msg: String) -> void:
	log_lines.append(msg)
	if log_lines.size() > 60:
		log_lines.pop_front()


func log_all(msgs: Array) -> void:
	for m in msgs:
		add_log(m)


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
		Events.fire(self, "revealed", {"unit": u})


func defeat(u) -> void:
	u.alive = false
	fx.append({"type": "defeat", "u": u})
	if u.side == "player":
		u.retreated = true
		add_log("%s 撤退了" % u.name)
	else:
		add_log("%s 被擊敗" % u.name)
	Events.fire(self, "defeated", {"unit": u})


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
	Events.fire(self, "turn_start", {"side": side})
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


# ---------------------------------------------------------------- 事件與勝敗（events.gd）

func run_actions(actions: Array) -> void:
	Events.run_actions(self, actions)


func check_result() -> void:
	Events.check_result(self)


func roster_snapshot(roster: Dictionary) -> Dictionary:
	var out := roster.duplicate(true)
	for u in units:
		if u.side == "player" and DB.CHARACTERS.has(u.id):
			out[u.id] = u.to_roster()
	return out
