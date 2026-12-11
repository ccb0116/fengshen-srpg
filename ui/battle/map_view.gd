extends RefCounted
## 戰鬥地圖：地形、移動／攻擊範圍、單位、游標。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")

static func tile_rect(s, p: Vector2i) -> Rect2:
	return Rect2(s.map_origin + Vector2(p) * Kit.TILE, Vector2(Kit.TILE, Kit.TILE))


static func draw_map(k, s) -> void:
	for y in s.battle.height:
		for x in s.battle.width:
			var p := Vector2i(x, y)
			var key: String = s.battle.terrain_key(p)
			var r := tile_rect(s, p)
			var col: Color = DB.TERRAIN[key]["color"]
			k.ci.draw_rect(r, col)
			match key:
				"F":
					var c := r.get_center()
					k.ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(-12, 10), c + Vector2(12, 10)]), col.darkened(0.3))
				"M":
					var c2 := r.get_center()
					k.ci.draw_colored_polygon(PackedVector2Array([c2 + Vector2(0, -16), c2 + Vector2(-18, 14), c2 + Vector2(18, 14)]), col.darkened(0.25))
				"W":
					k.ci.draw_line(r.position + Vector2(8, 18), r.position + Vector2(40, 18), col.lightened(0.3), 2)
					k.ci.draw_line(r.position + Vector2(8, 32), r.position + Vector2(40, 32), col.lightened(0.3), 2)
				"#":
					k.ci.draw_rect(r.grow(-3), col.darkened(0.2), false, 2)
				"G":
					k.ci.draw_rect(r.grow(-6), Color("5a3a1f"), false, 3)
				"T":
					k.text(r.position + Vector2(0, 32), "府", 20, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, Kit.TILE)
			k.ci.draw_rect(r, Color(0, 0, 0, 0.18), false, 1)


static func draw_highlights(k, s) -> void:
	if s.state == "move":
		for p in s.reach:
			k.ci.draw_rect(tile_rect(s, p).grow(-1), Color(0.3, 0.55, 1.0, 0.45))
		# 選取時只顯示原位置的攻擊範圍；移動確定後才在新位置顯示
		draw_attack_range(k, s, s.move_origin)
	if s.state == "menu" and s.menu_kind == "action":
		draw_attack_range(k, s, s.selected.pos)
	if s.state == "inspect":
		for p in s.inspect_reach:
			k.ci.draw_rect(tile_rect(s, p).grow(-1), Color(1.0, 0.6, 0.2, 0.4))
		if s.inspect_unit != null:
			draw_attack_range(k, s, s.inspect_unit.pos, s.inspect_unit)
	if s.state == "target":
		var col := Color(1.0, 0.3, 0.25, 0.35)
		if s.target_mode != "attack":
			col = Color(0.7, 0.35, 1.0, 0.35)
		for q in s.target_tiles:
			k.ci.draw_rect(tile_rect(s, q).grow(-1), col)
		for t in s.target_list:
			k.ci.draw_rect(tile_rect(s, t.pos).grow(-2), Color("ffe066"), false, 3)


static func draw_attack_range(k, s, center: Vector2i, u = null) -> void:
	if u == null:
		u = s.selected
	if u == null or u.disguised or not u.can_attack():
		return
	for q in s.battle.tiles_in_range(center, u.atk_range()):
		k.ci.draw_rect(tile_rect(s, q).grow(-3), Color("b00000"), false, 3)


static func draw_units(k, s) -> void:
	for u in s.battle.units:
		if not u.alive:
			continue
		var r := tile_rect(s, u.pos).grow(-6)
		var col: Color = Kit.SIDE_COLORS[u.shown_side()]
		if u.acted and s.battle.phase == u.side:
			col = col.lerp(Color("444444"), 0.55)
		k.ci.draw_rect(r, col)
		k.ci.draw_rect(r, Color(0, 0, 0, 0.6), false, 2)
		if u == s.selected:
			k.ci.draw_rect(r.grow(3), Color.WHITE, false, 2)
		var label: String = "女" if u.disguised else u.short
		k.text(r.position + Vector2(0, 25), label, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if u.is_lord:
			k.ci.draw_circle(r.position + Vector2(5, 5), 4, Color("f2d36b"))
		# HP 條
		if u.shown_side() != "npc":
			var ratio := float(u.hp) / float(u.max_hp)
			k.ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x, 5)), Color(0, 0, 0, 0.7))
			k.ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x * ratio, 5)),
				Color("5ad15a") if ratio > 0.5 else (Color("e0c040") if ratio > 0.25 else Color("e05040")))


static func draw_hover(k, s) -> void:
	if s.hover.x >= 0 and s.state != "dialogue" and s.state != "result":
		k.ci.draw_rect(tile_rect(s, s.hover), Color(1, 1, 1, 0.9), false, 2)
