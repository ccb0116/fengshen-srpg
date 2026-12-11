extends RefCounted
## 右側資訊面板、戰鬥預測、下方提示列。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")

static func focus_unit(s):
	if s.hover.x >= 0:
		var h = s.battle.unit_at(s.hover)
		if h != null:
			return h
	if s.state == "inspect" and s.inspect_unit != null:
		return s.inspect_unit
	return s.selected


static func draw_panel(k, s) -> void:
	k.ci.draw_rect(Rect2(Kit.PANEL_X - 8, 0, 1280 - Kit.PANEL_X + 8, 720), Color("22222b"))
	var x := Kit.PANEL_X
	k.text(Vector2(x, 30), s.battle.stage["title"], 20, Color("f2d36b"))
	k.wrapped(Vector2(x, 54), s.battle.stage.get("goal", ""), Kit.PANEL_W, 13, Color("c8c0b0"))
	var phase_name: String = {"player": "我軍行動", "guest": "友軍行動", "enemy": "敵軍行動"}.get(s.battle.phase, "")
	var limit: int = s.battle.stage.get("turn_limit", 0)
	var turn_txt := "第 %d 回合" % s.battle.turn + (" / %d" % limit if limit > 0 else "")
	k.text(Vector2(x, 122), "%s　%s%s" % [turn_txt, phase_name, "（加速）" if s.fast else ""], 16, Color.WHITE)

	var y := 146.0
	var u = focus_unit(s)
	if u != null:
		k.ci.draw_rect(Rect2(x - 4, y, Kit.PANEL_W + 4, 236), Color("2c2c37"))
		var side_name: String = Kit.SIDE_NAMES[u.shown_side()]
		k.text(Vector2(x + 4, y + 26), u.display_name(), 22, Kit.SIDE_COLORS[u.shown_side()].lightened(0.35))
		var lv_txt := "" if u.shown_side() == "npc" else "　Lv %d" % u.lv
		k.text(Vector2(x + 140, y + 24), side_name + lv_txt, 15, Color("d0d0d0"))
		if u.disguised:
			k.text(Vector2(x + 4, y + 54), "看起來只是普通的宮女……", 15, Color("c0c0c0"))
		elif u.shown_side() != "npc":
			k.text(Vector2(x + 4, y + 50), u.cls + ("　主君" if u.is_lord else ""), 15, Color("c0c0c0"))
			bar(k, Vector2(x + 4, y + 60), "HP", u.hp, u.max_hp, Color("5ad15a"))
			if u.max_mp > 0:
				bar(k, Vector2(x + 4, y + 82), "MP", u.mp, u.max_mp, Color("5a9ae0"))
			k.text(Vector2(x + 4, y + 122), "武 %d　法 %d　體 %d　速 %d　運 %d" % [u.atk, u.mag, u.def, u.spd, u.luk], 15, Color.WHITE)
			if u.side == "player":
				k.text(Vector2(x + 4, y + 144), "經驗 %d / 100" % u.xp, 13, Color("a0a0a0"))
			var yy := y + 168
			for p in u.passives:
				k.text(Vector2(x + 4, yy), "被動・%s：%s" % [DB.PASSIVES[p]["name"], DB.PASSIVES[p]["desc"]], 13, Color("e8d9a8"))
				yy += 18
			var names: Array = []
			for sid in u.spells + u.treasures:
				names.append(DB.SKILLS[sid]["name"])
			if not names.is_empty():
				k.text(Vector2(x + 4, yy), "技能：" + "、".join(names), 13, Color("c8b8ff"))
		y += 244
	if s.hover.x >= 0:
		var tr: Dictionary = s.battle.terrain_at(s.hover)
		var extra := ""
		if tr["heal"] > 0:
			extra = "　每回合回復 %d%%" % int(tr["heal"] * 100)
		k.text(Vector2(x, y + 16), "地形：%s　減傷 %d%%%s" % [tr["name"], int(tr["def"] * 100), extra], 14, Color("d8d0c0"))
	y += 30
	draw_preview(k, s, Vector2(x, y))

	# 戰鬥紀錄
	var ly := 604.0
	k.ci.draw_rect(Rect2(x - 4, ly - 6, Kit.PANEL_W + 4, 116), Color("1c1c24"))
	var lines: Array = s.battle.log_lines.slice(maxi(0, s.battle.log_lines.size() - 6))
	for i in lines.size():
		k.text(Vector2(x, ly + 12 + i * 18), lines[i], 13, Color("c8c8c8"), HORIZONTAL_ALIGNMENT_LEFT, Kit.PANEL_W)


static func bar(k, pos: Vector2, label: String, v: int, mx: int, col: Color) -> void:
	k.text(pos + Vector2(0, 16), label, 14, Color("d0d0d0"))
	var r := Rect2(pos + Vector2(30, 4), Vector2(170, 14))
	k.ci.draw_rect(r, Color(0, 0, 0, 0.6))
	k.ci.draw_rect(Rect2(r.position, Vector2(r.size.x * float(v) / maxf(1.0, float(mx)), r.size.y)), col)
	k.text(pos + Vector2(208, 16), "%d / %d" % [v, mx], 14, Color.WHITE)


static func draw_preview(k, s, pos: Vector2) -> void:
	if s.state != "target" or s.hover.x < 0:
		return
	var t = s.battle.unit_at(s.hover)
	if t == null or not s.target_list.has(t):
		return
	# 預測時以移動後的位置計算
	var lines: Array = []
	match s.target_mode:
		"attack":
			var pv: Dictionary = s.battle.phys_preview(s.selected, t)
			lines.append("攻擊 %s：傷害 %d　命中 %d%%　爆擊 %d%%" % [t.display_name(), pv["dmg"], pv["hit"], pv["crit"]])
			if pv["dmg"] < t.hp and s.battle.can_counter(t, s.selected):
				var cv: Dictionary = s.battle.phys_preview(t, s.selected)
				lines.append("對方反擊：傷害 %d　命中 %d%%" % [cv["dmg"], cv["hit"]])
			else:
				lines.append("對方無法反擊")
		"skill":
			var sk: Dictionary = DB.SKILLS[s.current_skill]
			match sk["effect"]:
				"damage":
					lines.append("%s → %s：傷害 %d（必中，不會被反擊）" % [sk["name"], t.display_name(), s.battle.skill_amount(s.selected, t, s.current_skill)])
				"heal":
					lines.append("%s → %s：回復 %d" % [sk["name"], t.name, mini(s.battle.skill_amount(s.selected, t, s.current_skill), t.max_hp - t.hp)])
				"reveal":
					lines.append("照妖 → %s" % t.display_name())
		"item":
			lines.append("%s → %s" % [DB.ITEMS[s.current_item]["name"], t.name])
	k.ci.draw_rect(Rect2(pos.x - 4, pos.y, Kit.PANEL_W + 4, 22 + lines.size() * 20), Color("3a2c2c"))
	for i in lines.size():
		k.text(pos + Vector2(0, 18 + i * 20), lines[i], 14, Color("ffe8b0"), HORIZONTAL_ALIGNMENT_LEFT, Kit.PANEL_W)


static func draw_hint_bar(k, s) -> void:
	var hint := ""
	match s.state:
		"select":
			hint = "點選我軍（藍色）開始行動；點其他單位查看資訊與移動範圍。全部行動完會自動結束回合。"
		"inspect":
			hint = "橘色是該單位的移動範圍，紅色是它目前位置的攻擊範圍。點任意處返回。"
		"move":
			hint = "點藍色格子移動（紅色是目前位置的攻擊範圍，移動後會更新）。右鍵取消。"
		"menu":
			hint = "選擇行動。右鍵返回。"
		"target":
			hint = "點選黃框目標。右鍵返回。"
		"busy":
			hint = "電腦行動中……（F 鍵加速）"
	k.ci.draw_rect(Rect2(0, Kit.MAP_AREA.y, Kit.MAP_AREA.x, 720 - Kit.MAP_AREA.y), Color("1f1f27"))
	k.text(Vector2(12, Kit.MAP_AREA.y + 30), hint, 15, Color("c8c0b0"))
