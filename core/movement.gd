extends RefCounted
## 移動規則：地形消耗、移動範圍、距離與射程格子。
## 所有函式都是靜態的，第一個參數 b 是 battle_state。

const DB = preload("res://data/db.gd")
const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


static func dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func move_cost(b, u, p: Vector2i) -> int:
	return b.terrain_at(p)["cost"][u.move_type()]


static func nearest_free(b, p: Vector2i, u) -> Vector2i:
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var q := p + Vector2i(dx, dy)
				if absi(dx) + absi(dy) != r or not b.in_bounds(q):
					continue
				if b.unit_at(q) == null and move_cost(b, u, q) < DB.IMPASSABLE:
					return q
	return p


## 回傳 {Vector2i: 已用移動力}，只含能停留的格子（含原地）。
## 可穿過友軍，不可穿過敵軍與平民。
static func reachable(b, u) -> Dictionary:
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
		for d in DIRS:
			var n: Vector2i = cur + d
			if not b.in_bounds(n):
				continue
			var c := move_cost(b, u, n)
			if c >= DB.IMPASSABLE:
				continue
			var occ = b.unit_at(n)
			if occ != null and occ != u and not b.is_friendly(u, occ):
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
		var occ = b.unit_at(p)
		if occ == null or occ == u:
			out[p] = best[p]
	return out


## 與 from 距離介於 r[0]～r[1] 的格子
static func tiles_in_range(b, from: Vector2i, r: Array) -> Array:
	var out: Array = []
	for dx in range(-r[1], r[1] + 1):
		for dy in range(-r[1], r[1] + 1):
			var d := absi(dx) + absi(dy)
			var q := from + Vector2i(dx, dy)
			if d >= r[0] and d <= r[1] and b.in_bounds(q):
				out.append(q)
	return out
