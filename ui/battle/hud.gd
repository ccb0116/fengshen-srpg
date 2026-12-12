extends RefCounted
## 戰鬥畫面上的小視窗：回合列、勝利條件按鈕、地形、操作提示、游標單位資訊、攻擊預測、
## 回合橫幅、跳出的傷害數字。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")
const MapView = preload("res://ui/battle/map_view.gd")

const GOAL_BUTTON := Rect2(1128, 10, 140, 34)
const PHASE_NAMES := {"player": "我軍行動", "guest": "友軍行動", "enemy": "敵軍行動"}


static func draw_turn_bar(k, s) -> void:
	var r := Rect2(12, 10, 260, 34)
	k.panel(r)
	var limit: int = s.battle.stage.get("turn_limit", 0)
	var turn_txt := "第 %d 回合" % s.battle.turn + (" / %d" % limit if limit > 0 else "")
	var txt := "%s　%s%s" % [turn_txt, PHASE_NAMES.get(s.battle.phase, ""), "（加速）" if s.fast else ""]
	k.text(Vector2(r.position.x, 33), txt, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


static func draw_terrain(k, s) -> void:
	if s.hover.x < 0:
		return
	var tr: Dictionary = s.battle.terrain_at(s.hover)
	var txt := "%s　減傷 %d%%" % [tr["name"], int(tr["def"] * 100)]
	if tr["heal"] > 0:
		txt += "　回復 %d%%" % int(tr["heal"] * 100)
	var w: float = k.font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 32
	var r := Rect2(1268 - w, 674, w, 34)
	k.panel(r)
	k.text(Vector2(r.position.x, 697), txt, 15, Color("d8d0c0"), HORIZONTAL_ALIGNMENT_CENTER, w)


static func hint_text(s) -> String:
	match s.state:
		"select":
			return "左鍵點我軍開始行動，點其他單位看移動範圍。右鍵點單位看能力，右鍵點空地開系統選單。"
		"inspect":
			return "橘色是該單位的移動範圍，紅色是它目前位置的攻擊範圍。點任意處返回。"
		"move":
			return "點藍色格子移動（紅色是目前位置的攻擊範圍，移動後會更新）。右鍵取消。"
		"menu":
			return "選擇行動。右鍵返回。"
		"target":
			return "點選黃框目標。右鍵返回。"
		"busy":
			return "" if s.battle.phase == "player" else "電腦行動中……（F 鍵加速）"
	return ""


static func draw_hint(k, s) -> void:
	var hint := hint_text(s)
	if hint == "" or s.overlay != "":
		return
	var w: float = k.font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24
	var r := Rect2(12, 674, w, 34)
	k.panel(r, 0.78)
	k.text(Vector2(24, 696), hint, 14, Color("c8c0b0"))


## 游標停在單位上：一般狀態顯示單位資訊；選目標時顯示攻擊預測。
static func draw_unit_info(k, s) -> void:
	if s.hover.x < 0:
		return
	var u = s.battle.unit_at(s.hover)
	if u == null:
		return
	if s.state == "target":
		if s.target_list.has(u):
			_draw_preview(k, s, u)
		return
	var npc: bool = u.shown_side() == "npc"
	var h := 40.0 if npc or u.disguised else (84.0 if u.max_mp > 0 else 64.0)
	var box := _box_near(s, u.pos, Vector2(220, h))
	k.panel(box)
	var x := box.position.x + 10
	var y := box.position.y
	k.text(Vector2(x, y + 24), u.display_name(), 17, Kit.SIDE_COLORS[u.shown_side()].lightened(0.35))
	var tag: String = Kit.SIDE_NAMES[u.shown_side()] + ("" if npc else "　Lv %d" % u.lv)
	k.text(Vector2(box.end.x - 10, y + 23), tag, 13, Color("d0d0d0"), HORIZONTAL_ALIGNMENT_RIGHT, -1)
	if npc or u.disguised:
		return
	var hp: float = s.anim_hp.get(u, float(u.hp))
	k.bar(Vector2(x, y + 34), "HP", hp, u.max_hp, Color("5ad15a"), 100)
	if u.max_mp > 0:
		k.bar(Vector2(x, y + 54), "MP", u.mp, u.max_mp, Color("5a9ae0"), 100)


static func _draw_preview(k, s, t) -> void:
	var lines: Array = []
	match s.target_mode:
		"attack":
			var pv: Dictionary = s.battle.phys_preview(s.selected, t)
			lines.append("攻擊 %s" % t.display_name())
			lines.append("傷害 %d　命中 %d%%　爆擊 %d%%" % [pv["dmg"], pv["hit"], pv["crit"]])
			if pv["dmg"] < t.hp and s.battle.can_counter(t, s.selected):
				var cv: Dictionary = s.battle.phys_preview(t, s.selected)
				lines.append("對方反擊：傷害 %d　命中 %d%%" % [cv["dmg"], cv["hit"]])
			else:
				lines.append("對方無法反擊")
		"skill":
			var sk: Dictionary = DB.SKILLS[s.current_skill]
			match sk["effect"]:
				"damage":
					lines.append("%s → %s" % [sk["name"], t.display_name()])
					lines.append("傷害 %d（必中，不會被反擊）" % s.battle.skill_amount(s.selected, t, s.current_skill))
				"heal":
					lines.append("%s → %s" % [sk["name"], t.name])
					lines.append("回復 %d" % mini(s.battle.skill_amount(s.selected, t, s.current_skill), t.max_hp - t.hp))
				"reveal":
					lines.append("照妖 → %s" % t.display_name())
		"item":
			lines.append("%s → %s" % [DB.ITEMS[s.current_item]["name"], t.name])
	var box := _box_near(s, t.pos, Vector2(280, 16 + lines.size() * 22))
	k.ci.draw_rect(box, Color(0.23, 0.17, 0.17, 0.92))
	k.ci.draw_rect(box, Color("c9a85c"), false, 1)
	for i in lines.size():
		k.text(box.position + Vector2(12, 24 + i * 22), lines[i], 14, Color("ffe8b0") if i > 0 else Color.WHITE)


## 放在單位右側；超出畫面就改放左側，並保持在畫面內。
static func _box_near(s, tile: Vector2i, size: Vector2) -> Rect2:
	var r: Rect2 = MapView.tile_rect(s, tile)
	var p := r.position + Vector2(Kit.TILE + 8, -6)
	if p.x + size.x > Kit.MAP_AREA.x - 8:
		p.x = r.position.x - size.x - 8
	p.y = clampf(p.y, 52, Kit.MAP_AREA.y - size.y - 52)
	return Rect2(p, size)


static func draw_banner(k, s) -> void:
	var left: int = s.banner_until - Time.get_ticks_msec()
	if left <= 0 or s.banner_text == "":
		return
	var a := clampf(left / 250.0, 0.0, 1.0)
	k.ci.draw_rect(Rect2(0, 300, 1280, 76), Color(0.05, 0.05, 0.08, 0.8 * a))
	k.ci.draw_rect(Rect2(0, 300, 1280, 2), Color(0.79, 0.66, 0.36, a))
	k.ci.draw_rect(Rect2(0, 374, 1280, 2), Color(0.79, 0.66, 0.36, a))
	k.text(Vector2(0, 350), s.banner_text, 32, Color(0.95, 0.83, 0.42, a), HORIZONTAL_ALIGNMENT_CENTER, 1280)


static func draw_popups(k, s) -> void:
	var now := Time.get_ticks_msec()
	for p in s.popups:
		var x := clampf((now - p["t0"]) / (p["dur"] * 1000.0), 0.0, 1.0)
		var r: Rect2 = MapView.tile_rect(s, p["tile"])
		var pos := r.position + Vector2(-24, 10 + p["dy"] - 22.0 * x)
		var c: Color = p["color"]
		c.a = 1.0 if x < 0.7 else (1.0 - x) / 0.3
		var shadow := Color(0, 0, 0, c.a * 0.8)
		k.text(pos + Vector2(2, 2), p["text"], p["size"], shadow, HORIZONTAL_ALIGNMENT_CENTER, Kit.TILE + 48)
		k.text(pos, p["text"], p["size"], c, HORIZONTAL_ALIGNMENT_CENTER, Kit.TILE + 48)
