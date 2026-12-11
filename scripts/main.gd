extends Node2D
## 主畫面：繪製地圖與介面、處理滑鼠操作、串接回合流程。
## 原型階段全部用色塊與文字繪製，不需要任何圖檔。

const GameData = preload("res://scripts/game_data.gd")
const Stages = preload("res://scripts/stages.gd")
const Battle = preload("res://scripts/battle.gd")
const AI = preload("res://scripts/ai.gd")

const TILE := 48
const MAP_AREA := Vector2(960, 672)
const PANEL_X := 972.0
const PANEL_W := 296.0
const MENU_W := 150.0
const MENU_H := 34.0
const AI_MOVE_DELAY := 0.22
const AI_ACT_DELAY := 0.35

signal dialogue_finished

var font: Font
var state := "title"
var battle = null
var stage_index := 0
var roster := {}
var selected = null
var move_origin := Vector2i.ZERO
var moved_before := false
var reach := {}
var inspect_unit = null
var inspect_reach := {}
var menu_kind := ""          # action / spell / treasure / item
var target_mode := ""        # attack / skill / item
var target_list: Array = []
var target_tiles: Array = []
var current_skill := ""
var current_item := ""
var dialogue: Array = []
var hover := Vector2i(-1, -1)
var map_origin := Vector2.ZERO
var fast := false


func _ready() -> void:
	font = _make_font()
	RenderingServer.set_default_clear_color(Color("17171d"))
	queue_redraw()


func _make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft JhengHei", "Microsoft JhengHei UI", "Microsoft YaHei",
		"PingFang TC", "Heiti TC", "Noto Sans CJK TC", "Noto Sans TC",
		"Noto Sans CJK JP", "WenQuanYi Zen Hei", "sans-serif",
	])
	return f


# ================================================================ 流程

func start_stage(i: int) -> void:
	stage_index = i
	battle = Battle.new(Stages.ALL[i], roster)
	_compute_origin()
	selected = null
	state = "busy"
	await play_dialogue(battle.stage.get("intro", []))
	battle.start_phase("player")
	if await resolve():
		return
	state = "select"
	queue_redraw()


func _compute_origin() -> void:
	map_origin = Vector2(
		floorf((MAP_AREA.x - battle.width * TILE) / 2.0),
		floorf((MAP_AREA.y - battle.height * TILE) / 2.0))


func play_dialogue(lines: Array) -> void:
	if lines.is_empty():
		return
	dialogue = lines.duplicate()
	var prev := state
	state = "dialogue"
	queue_redraw()
	await dialogue_finished
	state = prev
	queue_redraw()


## 播放待播劇情；若已分出勝負，切到結算畫面並回傳 true。
func resolve() -> bool:
	while not battle.pending_dialogue.is_empty():
		var lines: Array = battle.pending_dialogue.duplicate()
		battle.pending_dialogue.clear()
		await play_dialogue(lines)
	if battle.result != "":
		selected = null
		state = "result"
		queue_redraw()
		return true
	return false


func after_player_action() -> void:
	selected = null
	reach = {}
	state = "busy"
	queue_redraw()
	if await resolve():
		return
	if battle.all_acted("player"):
		await end_player_turn()
	else:
		state = "select"
		queue_redraw()


func end_player_turn() -> void:
	state = "busy"
	selected = null
	reach = {}
	for side in ["guest", "enemy"]:
		battle.next_phase()
		if await resolve():
			return
		await run_ai(side)
		if await resolve():
			return
	battle.next_phase()
	if await resolve():
		return
	state = "select"
	queue_redraw()


func run_ai(side: String) -> void:
	var order: Array = battle.living(side)
	for u in order:
		if not u.alive or u.acted or u.side != side:
			continue
		var plan: Dictionary = AI.plan(battle, u)
		selected = u
		if plan["move"] != u.pos:
			battle.move_unit(u, plan["move"])
			queue_redraw()
			await _pause(AI_MOVE_DELAY)
		match plan["action"]:
			"attack":
				battle.do_attack(u, plan["target"])
			"skill":
				battle.do_skill(u, plan["skill"], plan["target"])
			_:
				battle.wait(u)
		queue_redraw()
		if plan["action"] != "wait":
			await _pause(AI_ACT_DELAY)
		if await resolve():
			return
	selected = null


func _pause(t: float) -> void:
	if fast:
		t *= 0.25
	await get_tree().create_timer(t).timeout


func continue_after_win() -> void:
	roster = battle.roster_snapshot(roster)
	state = "busy"
	await play_dialogue(battle.stage.get("outro", []))
	if stage_index + 1 < Stages.ALL.size():
		start_stage(stage_index + 1)
	else:
		state = "ending"
		queue_redraw()


# ================================================================ 玩家操作

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover = _mouse_tile()
		queue_redraw()
		return
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if state == "dialogue":
					_advance_dialogue()
			KEY_ESCAPE:
				_on_cancel()
			KEY_F:
				fast = not fast
				queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_on_click()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_on_cancel()


func _mouse_tile() -> Vector2i:
	if battle == null:
		return Vector2i(-1, -1)
	var m := get_local_mouse_position() - map_origin
	if m.x < 0 or m.y < 0:
		return Vector2i(-1, -1)
	var t := Vector2i(int(m.x / TILE), int(m.y / TILE))
	return t if battle.in_bounds(t) else Vector2i(-1, -1)


func _on_click() -> void:
	if state == "dialogue":
		_advance_dialogue()
		return
	var mp := get_local_mouse_position()
	for b in _buttons():
		if b["rect"].has_point(mp):
			if b.get("enabled", true):
				_on_button(b["id"])
			return
	var t := _mouse_tile()
	match state:
		"select":
			if t.x < 0:
				return
			var u = battle.unit_at(t)
			if u != null and u.side == "player" and not u.acted:
				_select(u)
			elif u != null:
				inspect_unit = u
				inspect_reach = battle.reachable(u) if u.move_points() > 0 and not u.disguised else {}
				state = "inspect"
		"inspect":
			inspect_unit = null
			inspect_reach = {}
			state = "select"
		"move":
			if t.x >= 0 and reach.has(t):
				selected.pos = t
				_open_menu("action")
			else:
				_on_cancel()
		"target":
			if t.x < 0:
				return
			var tu = battle.unit_at(t)
			if tu != null and target_list.has(tu):
				_execute_target(tu)
	queue_redraw()


func _on_cancel() -> void:
	match state:
		"move":
			selected = null
			reach = {}
			state = "select"
		"inspect":
			inspect_unit = null
			inspect_reach = {}
			state = "select"
		"menu":
			if menu_kind == "action":
				selected.pos = move_origin
				selected.moved_this_turn = moved_before
				state = "move"
			else:
				_open_menu("action")
		"target":
			if target_mode == "attack":
				_open_menu("action")
			elif target_mode == "item":
				_open_menu("item")
			else:
				_open_menu(GameData.SKILLS[current_skill]["kind"])
	queue_redraw()


func _select(u) -> void:
	selected = u
	move_origin = u.pos
	moved_before = u.moved_this_turn
	reach = battle.reachable(u)
	state = "move"


func _advance_dialogue() -> void:
	if not dialogue.is_empty():
		dialogue.pop_front()
	queue_redraw()
	if dialogue.is_empty():
		dialogue_finished.emit()


func _open_menu(kind: String) -> void:
	menu_kind = kind
	state = "menu"
	queue_redraw()


func _menu_entries() -> Array:
	var u = selected
	var out: Array = []
	match menu_kind:
		"action":
			out.append({"id": "attack", "label": "攻擊", "enabled": not battle.attack_targets(u, u.pos).is_empty()})
			if not u.spells.is_empty():
				out.append({"id": "spell", "label": "法術", "enabled": true})
			if not u.treasures.is_empty():
				out.append({"id": "treasure", "label": "法寶技", "enabled": true})
			if not battle.items.is_empty():
				out.append({"id": "item", "label": "道具", "enabled": true})
			out.append({"id": "wait", "label": "待機", "enabled": true})
			out.append({"id": "back", "label": "取消", "enabled": true})
		"spell", "treasure":
			var lst: Array = u.spells if menu_kind == "spell" else u.treasures
			for sid in lst:
				var s: Dictionary = GameData.SKILLS[sid]
				var ok: bool = battle.skill_usable(u, sid) and not battle.skill_targets(u, sid, u.pos).is_empty()
				var cost := "MP %d" % s["mp"]
				if s["hp"] > 0:
					cost += " HP %d" % s["hp"]
				out.append({"id": "skill:" + sid, "label": "%s（%s）" % [s["name"], cost], "enabled": ok})
			out.append({"id": "back", "label": "返回", "enabled": true})
		"item":
			for iid in battle.items:
				var it: Dictionary = GameData.ITEMS[iid]
				var ok2: bool = not battle.item_targets(u, iid).is_empty()
				out.append({"id": "item:" + iid, "label": "%s ×%d" % [it["name"], battle.items[iid]], "enabled": ok2})
			out.append({"id": "back", "label": "返回", "enabled": true})
	return out


func _commit_move() -> void:
	var dest: Vector2i = selected.pos
	selected.pos = move_origin
	selected.moved_this_turn = moved_before
	battle.move_unit(selected, dest)


func _on_button(id: String) -> void:
	match id:
		"new_game":
			roster = {}
			start_stage(0)
			return
		"stage2":
			roster = {}
			start_stage(1)
			return
		"retry":
			start_stage(stage_index)
			return
		"to_title":
			battle = null
			state = "title"
		"continue":
			continue_after_win()
			return
		"end_turn":
			end_player_turn()
			return
		"attack":
			target_mode = "attack"
			target_list = battle.attack_targets(selected, selected.pos)
			target_tiles = battle.tiles_in_range(selected.pos, selected.atk_range())
			state = "target"
		"spell", "treasure", "item":
			_open_menu(id)
		"wait":
			_commit_move()
			battle.wait(selected)
			after_player_action()
			return
		"back":
			_on_cancel()
			return
		_:
			if id.begins_with("skill:"):
				current_skill = id.substr(6)
				target_mode = "skill"
				target_list = battle.skill_targets(selected, current_skill, selected.pos)
				target_tiles = battle.tiles_in_range(selected.pos, GameData.SKILLS[current_skill]["range"])
				state = "target"
			elif id.begins_with("item:"):
				current_item = id.substr(5)
				target_mode = "item"
				target_list = battle.item_targets(selected, current_item)
				target_tiles = battle.tiles_in_range(selected.pos, GameData.ITEMS[current_item]["range"])
				state = "target"
	queue_redraw()


func _execute_target(t) -> void:
	_commit_move()
	match target_mode:
		"attack":
			battle.do_attack(selected, t)
		"skill":
			battle.do_skill(selected, current_skill, t)
		"item":
			battle.use_item(selected, current_item, t)
	after_player_action()


## 依目前狀態列出可點的按鈕：{rect, id, label, enabled}
func _buttons() -> Array:
	var out: Array = []
	match state:
		"title":
			out.append({"rect": Rect2(540, 380, 200, 48), "id": "new_game", "label": "開始遊戲"})
			out.append({"rect": Rect2(540, 444, 200, 48), "id": "stage2", "label": "直接玩第 2 關"})
		"result":
			if battle.result == "win":
				out.append({"rect": Rect2(540, 400, 200, 48), "id": "continue", "label": "繼續"})
			else:
				out.append({"rect": Rect2(540, 400, 200, 48), "id": "retry", "label": "重新挑戰"})
				out.append({"rect": Rect2(540, 464, 200, 48), "id": "to_title", "label": "回標題"})
		"ending":
			out.append({"rect": Rect2(540, 440, 200, 48), "id": "to_title", "label": "回標題"})
		"select", "inspect":
			if battle.phase == "player":
				out.append({"rect": Rect2(PANEL_X, 548, PANEL_W, 40), "id": "end_turn", "label": "結束回合"})
		"menu":
			var entries := _menu_entries()
			var base := _menu_origin(entries.size())
			for i in entries.size():
				var e: Dictionary = entries[i]
				out.append({"rect": Rect2(base + Vector2(0, i * MENU_H), Vector2(MENU_W + (60 if menu_kind != "action" else 0), MENU_H - 2)),
					"id": e["id"], "label": e["label"], "enabled": e["enabled"]})
	return out


func _menu_origin(count: int) -> Vector2:
	var p := map_origin + Vector2(selected.pos) * TILE + Vector2(TILE + 6, 0)
	var w := MENU_W + 60
	if p.x + w > MAP_AREA.x:
		p.x = map_origin.x + selected.pos.x * TILE - w - 6
	p.y = clampf(p.y, 4, MAP_AREA.y - count * MENU_H - 4)
	return p


# ================================================================ 繪圖

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("17171d"))
	match state:
		"title":
			_draw_title()
			_draw_buttons()
			return
		"ending":
			_draw_center_text("原型試玩結束", "感謝試玩！第 3 關「反出五關」之後的內容製作中。", Color("e8d9a8"))
			_draw_buttons()
			return
	if battle == null:
		return
	_draw_map()
	_draw_highlights()
	_draw_units()
	_draw_hover()
	_draw_panel()
	_draw_hint_bar()
	if state == "menu":
		_draw_buttons()
	elif state in ["select", "inspect"]:
		_draw_buttons()
	if state == "dialogue":
		_draw_dialogue()
	if state == "result":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		var win: bool = battle.result == "win"
		_draw_center_text("勝利！" if win else "敗北……", battle.result_reason, Color("f2d36b") if win else Color("e06a5f"))
		_draw_buttons()


func _text(pos: Vector2, s: String, size := 16, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, s, align, width, size, color)


func _wrapped(pos: Vector2, s: String, width: float, size := 15, color := Color.WHITE, max_lines := -1) -> void:
	draw_multiline_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, max_lines, color,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND)


func _draw_title() -> void:
	_text(Vector2(0, 230), "封神榜戰棋", 64, Color("f2d36b"), HORIZONTAL_ALIGNMENT_CENTER, 1280)
	_text(Vector2(0, 290), "第一章　西岐保衛戰（原型）", 24, Color("d8d0c0"), HORIZONTAL_ALIGNMENT_CENTER, 1280)
	_text(Vector2(0, 680), "操作：左鍵選擇／確定　右鍵或 Esc 取消　空白鍵推進對話　F 切換電腦行動加速", 15, Color("9a958a"), HORIZONTAL_ALIGNMENT_CENTER, 1280)


func _draw_center_text(title: String, sub: String, color: Color) -> void:
	_text(Vector2(0, 300), title, 56, color, HORIZONTAL_ALIGNMENT_CENTER, 1280)
	_text(Vector2(0, 350), sub, 22, Color("e0e0e0"), HORIZONTAL_ALIGNMENT_CENTER, 1280)


func _tile_rect(p: Vector2i) -> Rect2:
	return Rect2(map_origin + Vector2(p) * TILE, Vector2(TILE, TILE))


func _draw_map() -> void:
	for y in battle.height:
		for x in battle.width:
			var p := Vector2i(x, y)
			var key: String = battle.terrain_key(p)
			var r := _tile_rect(p)
			var col: Color = GameData.TERRAIN[key]["color"]
			draw_rect(r, col)
			match key:
				"F":
					var c := r.get_center()
					draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14), c + Vector2(-12, 10), c + Vector2(12, 10)]), col.darkened(0.3))
				"M":
					var c2 := r.get_center()
					draw_colored_polygon(PackedVector2Array([c2 + Vector2(0, -16), c2 + Vector2(-18, 14), c2 + Vector2(18, 14)]), col.darkened(0.25))
				"W":
					draw_line(r.position + Vector2(8, 18), r.position + Vector2(40, 18), col.lightened(0.3), 2)
					draw_line(r.position + Vector2(8, 32), r.position + Vector2(40, 32), col.lightened(0.3), 2)
				"#":
					draw_rect(r.grow(-3), col.darkened(0.2), false, 2)
				"G":
					draw_rect(r.grow(-6), Color("5a3a1f"), false, 3)
				"T":
					_text(r.position + Vector2(0, 32), "府", 20, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, TILE)
			draw_rect(r, Color(0, 0, 0, 0.18), false, 1)


func _draw_highlights() -> void:
	if state == "move":
		for p in reach:
			draw_rect(_tile_rect(p).grow(-1), Color(0.3, 0.55, 1.0, 0.45))
		# 選取時只顯示原位置的攻擊範圍；移動確定後才在新位置顯示
		_draw_attack_range(move_origin)
	if state == "menu" and menu_kind == "action":
		_draw_attack_range(selected.pos)
	if state == "inspect":
		if inspect_unit != null:
			_draw_attack_range(inspect_unit.pos, inspect_unit)
		for p in inspect_reach:
			draw_rect(_tile_rect(p).grow(-4), Color(1.0, 0.75, 0.2, 0.9), false, 2)
	if state == "target":
		var col := Color(1.0, 0.3, 0.25, 0.35)
		if target_mode != "attack":
			col = Color(0.7, 0.35, 1.0, 0.35)
		for q in target_tiles:
			draw_rect(_tile_rect(q).grow(-1), col)
		for t in target_list:
			draw_rect(_tile_rect(t.pos).grow(-2), Color("ffe066"), false, 3)


func _draw_attack_range(center: Vector2i, u = null) -> void:
	if u == null:
		u = selected
	if u == null or u.disguised or not u.can_attack():
		return
	for q in battle.tiles_in_range(center, u.atk_range()):
		draw_rect(_tile_rect(q).grow(-1), Color(1.0, 0.3, 0.25, 0.35))


func _draw_units() -> void:
	for u in battle.units:
		if not u.alive:
			continue
		var r := _tile_rect(u.pos).grow(-6)
		var col: Color = GameData.SIDE_COLORS[u.shown_side()]
		if u.acted and battle.phase == u.side:
			col = col.lerp(Color("444444"), 0.55)
		draw_rect(r, col)
		draw_rect(r, Color(0, 0, 0, 0.6), false, 2)
		if u == selected:
			draw_rect(r.grow(3), Color.WHITE, false, 2)
		var label: String = "女" if u.disguised else u.short
		_text(r.position + Vector2(0, 25), label, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if u.is_lord:
			draw_circle(r.position + Vector2(5, 5), 4, Color("f2d36b"))
		# HP 條
		if u.shown_side() != "npc":
			var ratio := float(u.hp) / float(u.max_hp)
			draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x, 5)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(r.position + Vector2(0, r.size.y - 5), Vector2(r.size.x * ratio, 5)),
				Color("5ad15a") if ratio > 0.5 else (Color("e0c040") if ratio > 0.25 else Color("e05040")))


func _draw_hover() -> void:
	if hover.x >= 0 and state != "dialogue" and state != "result":
		draw_rect(_tile_rect(hover), Color(1, 1, 1, 0.9), false, 2)


func _focus_unit():
	if hover.x >= 0:
		var h = battle.unit_at(hover)
		if h != null:
			return h
	if state == "inspect" and inspect_unit != null:
		return inspect_unit
	return selected


func _draw_panel() -> void:
	draw_rect(Rect2(PANEL_X - 8, 0, 1280 - PANEL_X + 8, 720), Color("22222b"))
	var x := PANEL_X
	_text(Vector2(x, 30), battle.stage["title"], 20, Color("f2d36b"))
	_wrapped(Vector2(x, 54), battle.stage.get("goal", ""), PANEL_W, 13, Color("c8c0b0"))
	var phase_name: String = {"player": "我軍行動", "guest": "友軍行動", "enemy": "敵軍行動"}.get(battle.phase, "")
	var limit: int = battle.stage.get("turn_limit", 0)
	var turn_txt := "第 %d 回合" % battle.turn + (" / %d" % limit if limit > 0 else "")
	_text(Vector2(x, 122), "%s　%s%s" % [turn_txt, phase_name, "（加速）" if fast else ""], 16, Color.WHITE)

	var y := 146.0
	var u = _focus_unit()
	if u != null:
		draw_rect(Rect2(x - 4, y, PANEL_W + 4, 236), Color("2c2c37"))
		var side_name: String = GameData.SIDE_NAMES[u.shown_side()]
		_text(Vector2(x + 4, y + 26), u.display_name(), 22, GameData.SIDE_COLORS[u.shown_side()].lightened(0.35))
		var lv_txt := "" if u.shown_side() == "npc" else "　Lv %d" % u.lv
		_text(Vector2(x + 140, y + 24), side_name + lv_txt, 15, Color("d0d0d0"))
		if u.disguised:
			_text(Vector2(x + 4, y + 54), "看起來只是普通的宮女……", 15, Color("c0c0c0"))
		elif u.shown_side() != "npc":
			_text(Vector2(x + 4, y + 50), u.cls + ("　主君" if u.is_lord else ""), 15, Color("c0c0c0"))
			_bar(Vector2(x + 4, y + 60), "HP", u.hp, u.max_hp, Color("5ad15a"))
			if u.max_mp > 0:
				_bar(Vector2(x + 4, y + 82), "MP", u.mp, u.max_mp, Color("5a9ae0"))
			_text(Vector2(x + 4, y + 122), "武 %d　法 %d　體 %d　速 %d　運 %d" % [u.atk, u.mag, u.def, u.spd, u.luk], 15, Color.WHITE)
			if u.side == "player":
				_text(Vector2(x + 4, y + 144), "經驗 %d / 100" % u.xp, 13, Color("a0a0a0"))
			var yy := y + 168
			for p in u.passives:
				_text(Vector2(x + 4, yy), "被動・%s：%s" % [GameData.PASSIVES[p]["name"], GameData.PASSIVES[p]["desc"]], 13, Color("e8d9a8"))
				yy += 18
			var names: Array = []
			for sid in u.spells + u.treasures:
				names.append(GameData.SKILLS[sid]["name"])
			if not names.is_empty():
				_text(Vector2(x + 4, yy), "技能：" + "、".join(names), 13, Color("c8b8ff"))
		y += 244
	if hover.x >= 0:
		var tr: Dictionary = battle.terrain_at(hover)
		var extra := ""
		if tr["heal"] > 0:
			extra = "　每回合回復 %d%%" % int(tr["heal"] * 100)
		_text(Vector2(x, y + 16), "地形：%s　減傷 %d%%%s" % [tr["name"], int(tr["def"] * 100), extra], 14, Color("d8d0c0"))
	y += 30
	_draw_preview(Vector2(x, y))

	# 戰鬥紀錄
	var ly := 604.0
	draw_rect(Rect2(x - 4, ly - 6, PANEL_W + 4, 116), Color("1c1c24"))
	var lines: Array = battle.log_lines.slice(maxi(0, battle.log_lines.size() - 6))
	for i in lines.size():
		_text(Vector2(x, ly + 12 + i * 18), lines[i], 13, Color("c8c8c8"), HORIZONTAL_ALIGNMENT_LEFT, PANEL_W)


func _bar(pos: Vector2, label: String, v: int, mx: int, col: Color) -> void:
	_text(pos + Vector2(0, 16), label, 14, Color("d0d0d0"))
	var r := Rect2(pos + Vector2(30, 4), Vector2(170, 14))
	draw_rect(r, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(r.position, Vector2(r.size.x * float(v) / maxf(1.0, float(mx)), r.size.y)), col)
	_text(pos + Vector2(208, 16), "%d / %d" % [v, mx], 14, Color.WHITE)


func _draw_preview(pos: Vector2) -> void:
	if state != "target" or hover.x < 0:
		return
	var t = battle.unit_at(hover)
	if t == null or not target_list.has(t):
		return
	# 預測時以移動後的位置計算
	var lines: Array = []
	match target_mode:
		"attack":
			var pv: Dictionary = battle.phys_preview(selected, t)
			lines.append("攻擊 %s：傷害 %d　命中 %d%%　爆擊 %d%%" % [t.display_name(), pv["dmg"], pv["hit"], pv["crit"]])
			if pv["dmg"] < t.hp and battle.can_counter(t, selected):
				var cv: Dictionary = battle.phys_preview(t, selected)
				lines.append("對方反擊：傷害 %d　命中 %d%%" % [cv["dmg"], cv["hit"]])
			else:
				lines.append("對方無法反擊")
		"skill":
			var s: Dictionary = GameData.SKILLS[current_skill]
			match s["effect"]:
				"damage":
					lines.append("%s → %s：傷害 %d（必中，不會被反擊）" % [s["name"], t.display_name(), battle.skill_amount(selected, t, current_skill)])
				"heal":
					lines.append("%s → %s：回復 %d" % [s["name"], t.name, mini(battle.skill_amount(selected, t, current_skill), t.max_hp - t.hp)])
				"reveal":
					lines.append("照妖 → %s" % t.display_name())
		"item":
			lines.append("%s → %s" % [GameData.ITEMS[current_item]["name"], t.name])
	draw_rect(Rect2(pos.x - 4, pos.y, PANEL_W + 4, 22 + lines.size() * 20), Color("3a2c2c"))
	for i in lines.size():
		_text(pos + Vector2(0, 18 + i * 20), lines[i], 14, Color("ffe8b0"), HORIZONTAL_ALIGNMENT_LEFT, PANEL_W)


func _draw_hint_bar() -> void:
	var hint := ""
	match state:
		"select":
			hint = "點選我軍（藍色）開始行動；點其他單位查看資訊與移動範圍。全部行動完會自動結束回合。"
		"inspect":
			hint = "紅色是該單位目前位置的攻擊範圍，黃框是它的移動範圍。點任意處返回。"
		"move":
			hint = "點藍色格子移動（紅色是目前位置的攻擊範圍，移動後會更新）。右鍵取消。"
		"menu":
			hint = "選擇行動。右鍵返回。"
		"target":
			hint = "點選黃框目標。右鍵返回。"
		"busy":
			hint = "電腦行動中……（F 鍵加速）"
	draw_rect(Rect2(0, MAP_AREA.y, MAP_AREA.x, 720 - MAP_AREA.y), Color("1f1f27"))
	_text(Vector2(12, MAP_AREA.y + 30), hint, 15, Color("c8c0b0"))


func _draw_buttons() -> void:
	var mp := get_local_mouse_position()
	for b in _buttons():
		var r: Rect2 = b["rect"]
		var enabled: bool = b.get("enabled", true)
		var col := Color("3b3b4a")
		if enabled and r.has_point(mp):
			col = Color("5a5a75")
		if not enabled:
			col = Color("2a2a30")
		draw_rect(r, col)
		draw_rect(r, Color("8a8070"), false, 1)
		_text(Vector2(r.position.x, r.position.y + r.size.y / 2 + 6), b["label"], 16,
			Color.WHITE if enabled else Color("707070"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_dialogue() -> void:
	if dialogue.is_empty():
		return
	var line: Array = dialogue[0]
	var box := Rect2(24, 500, 912, 160)
	if battle == null:
		box = Rect2(184, 500, 912, 160)
	draw_rect(box, Color(0.08, 0.07, 0.06, 0.92))
	draw_rect(box, Color("c9a85c"), false, 2)
	_text(box.position + Vector2(20, 34), line[0], 22, Color("f2d36b"))
	_wrapped(box.position + Vector2(20, 68), line[1], box.size.x - 40, 19, Color.WHITE)
	_text(box.position + Vector2(box.size.x - 150, box.size.y - 12), "點擊或空白鍵繼續 ▶", 13, Color("a09070"))
