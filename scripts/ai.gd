extends RefCounted
## 電腦方（敵軍、友軍）的行動決策。
## 對每個可到達的格子，評估「普通攻擊」與「法術／法寶技」的預期效果，挑分數最高者；
## 沒有可攻擊的目標時，朝最近的敵人前進（hold 型則原地不動）。

const GameData = preload("res://scripts/game_data.gd")


## 回傳 {"move": Vector2i, "action": "attack"/"skill"/"wait", "target": Unit 或 null, "skill": String}
static func plan(b, u) -> Dictionary:
	var stay := {"move": u.pos, "action": "wait", "target": null, "skill": ""}
	if u.ai == "idle" or u.disguised or not u.alive:
		return stay
	var reach: Dictionary = b.reachable(u)
	var hostiles: Array = []
	for o in b.units:
		if o.alive and b.is_hostile(u, o):
			hostiles.append(o)
	if hostiles.is_empty():
		return stay

	var best := {}
	var best_score := -INF
	var origin: Vector2i = u.pos
	for tile in reach:
		# 暫時移到該格計算（地形、光環都以該格為準）
		u.pos = tile
		var tile_bonus: float = float(b.terrain_at(tile)["def"]) * 10.0 - reach[tile] * 0.1
		for t in hostiles:
			var d: int = b.dist(tile, t.pos)
			var r: Array = u.atk_range()
			if u.can_attack() and d >= r[0] and d <= r[1]:
				var pv: Dictionary = b.phys_preview(u, t)
				var exp_dmg: float = pv["dmg"] * pv["hit"] / 100.0
				var score := exp_dmg + tile_bonus
				if pv["dmg"] >= t.hp:
					score += 40.0
				if t.is_lord:
					score += 8.0
				if b.can_counter(t, u):
					var cv: Dictionary = b.phys_preview(t, u)
					score -= cv["dmg"] * cv["hit"] / 100.0 * 0.6
				if score > best_score:
					best_score = score
					best = {"move": tile, "action": "attack", "target": t, "skill": ""}
			for sid in u.spells + u.treasures:
				var s: Dictionary = GameData.SKILLS[sid]
				if s["effect"] != "damage" or not b.skill_usable(u, sid):
					continue
				if d < s["range"][0] or d > s["range"][1]:
					continue
				var amt: int = b.skill_amount(u, t, sid)
				var sscore: float = float(amt) + tile_bonus - s["mp"] * 0.3
				if amt >= t.hp:
					sscore += 40.0
				if t.is_lord:
					sscore += 8.0
				if sscore > best_score:
					best_score = sscore
					best = {"move": tile, "action": "skill", "target": t, "skill": sid}
	u.pos = origin

	if not best.is_empty():
		return best
	if u.ai == "hold":
		return stay

	# 朝最近的敵人前進：以敵人位置為起點做距離圖（忽略其他單位）
	var dmap := _distance_map(b, u, hostiles)
	var target_tile: Vector2i = u.pos
	var best_d: int = dmap.get(u.pos, 1 << 20)
	for tile in reach:
		var dv: int = dmap.get(tile, 1 << 20)
		if dv < best_d or (dv == best_d and reach[tile] < reach.get(target_tile, 0)):
			best_d = dv
			target_tile = tile
	return {"move": target_tile, "action": "wait", "target": null, "skill": ""}


static func _distance_map(b, u, sources: Array) -> Dictionary:
	var dm := {}
	var frontier: Array = []
	for s in sources:
		dm[s.pos] = 0
		frontier.append(s.pos)
	while not frontier.is_empty():
		var bi := 0
		for i in range(1, frontier.size()):
			if dm[frontier[i]] < dm[frontier[bi]]:
				bi = i
		var cur: Vector2i = frontier[bi]
		frontier.remove_at(bi)
		for dvec in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = cur + dvec
			if not b.in_bounds(n):
				continue
			var c: int = b.move_cost(u, n)
			if c >= GameData.IMPASSABLE:
				continue
			var total: int = dm[cur] + c
			if not dm.has(n) or total < dm[n]:
				dm[n] = total
				if not frontier.has(n):
					frontier.append(n)
	return dm


## 依計畫執行（移動後行動）。
static func execute(b, u, p: Dictionary) -> void:
	b.move_unit(u, p["move"])
	if b.result != "":
		return
	match p["action"]:
		"attack":
			if p["target"] != null and p["target"].alive:
				b.do_attack(u, p["target"])
				return
		"skill":
			if p["target"] != null and p["target"].alive:
				b.do_skill(u, p["skill"], p["target"])
				return
	b.wait(u)
