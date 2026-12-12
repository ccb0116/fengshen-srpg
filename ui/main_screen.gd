extends Node2D
## 主畫面：狀態、滑鼠鍵盤操作、回合流程的串接。
## 實際繪製交給 ui/ 底下的各模組；關卡順序與隊伍交給 flow/game_flow.gd。

const DB = preload("res://data/db.gd")
const AI = preload("res://core/ai.gd")
const GameFlow = preload("res://flow/game_flow.gd")
const Kit = preload("res://ui/draw_kit.gd")
const MapView = preload("res://ui/battle/map_view.gd")
const Hud = preload("res://ui/battle/hud.gd")
const Windows = preload("res://ui/battle/windows.gd")
const ActionMenu = preload("res://ui/battle/action_menu.gd")
const DialogueBox = preload("res://ui/battle/dialogue_box.gd")
const Screens = preload("res://ui/screens.gd")

const AI_MOVE_DELAY := 0.22
const AI_ACT_DELAY := 0.35

signal dialogue_finished

var kit
var flow = GameFlow.new()
var state := "title"
var battle = null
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
# 地圖捲動（地圖比畫面大時）
var scroll := Vector2.ZERO
# 視窗：""（無）/ status / system / roster / log / goal
var overlay := ""
var status_unit = null
# 演出用狀態：顯示中的 HP、位移、閃爍、正在消失的單位、朝向、跳字、橫幅
var anim_hp := {}
var anim_offset := {}
var anim_flash := {}
var ghosts := {}
var facing := {}
var popups: Array = []
var banner_text := ""
var banner_until := 0


func _ready() -> void:
	kit = Kit.new(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color("17171d"))
	queue_redraw()


# ================================================================ 流程

func start_stage(i: int) -> void:
	flow.index = i
	battle = flow.create_battle()
	scroll = Vector2.ZERO
	_reset_anim()
	_compute_origin()
	selected = null
	overlay = ""
	state = "busy"
	await play_dialogue(battle.stage.get("intro", []))
	battle.start_phase("player")
	if await resolve():
		return
	await _show_banner("player")
	state = "select"
	overlay = "goal"
	queue_redraw()


## 地圖比畫面小就置中；比畫面大就依捲動位置顯示。
func _compute_origin() -> void:
	var size := Vector2(battle.width, battle.height) * Kit.TILE
	var o := Vector2.ZERO
	for i in 2:
		if size[i] <= Kit.MAP_AREA[i]:
			o[i] = floorf((Kit.MAP_AREA[i] - size[i]) / 2.0)
			scroll[i] = 0.0
		else:
			scroll[i] = clampf(scroll[i], 0.0, size[i] - Kit.MAP_AREA[i])
			o[i] = -scroll[i]
	map_origin = o


func _process(delta: float) -> void:
	if battle != null and state not in ["title", "ending"]:
		var dir := Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			dir.x -= 1
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			dir.x += 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			dir.y -= 1
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			dir.y += 1
		var m := get_local_mouse_position()
		if get_viewport().get_visible_rect().has_point(m) and overlay == "":
			if m.x < 12: dir.x -= 1
			if m.x > Kit.MAP_AREA.x - 12: dir.x += 1
			if m.y < 12: dir.y -= 1
			if m.y > Kit.MAP_AREA.y - 12: dir.y += 1
		if dir != Vector2.ZERO:
			scroll += dir * 600.0 * delta
			_compute_origin()
			hover = _mouse_tile()
	var now := Time.get_ticks_msec()
	popups = popups.filter(func(p): return now - p["t0"] < p["dur"] * 1000.0)
	queue_redraw()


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
		if not battle.living(side).is_empty():
			await _show_banner(side)
		await run_ai(side)
		if await resolve():
			return
	battle.next_phase()
	if await resolve():
		return
	await _show_banner("player")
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
			_face(u, plan["move"])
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
		_prime_fx()
		queue_redraw()
		if plan["action"] != "wait":
			await play_fx()
			await _pause(AI_ACT_DELAY * 0.5)
		if await resolve():
			return
	selected = null


func _pause(t: float) -> void:
	if fast:
		t *= 0.25
	await get_tree().create_timer(t).timeout


func continue_after_win() -> void:
	flow.complete_stage(battle)
	state = "busy"
	await play_dialogue(battle.stage.get("outro", []))
	if flow.has_next():
		flow.advance()
		start_stage(flow.index)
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
				if overlay != "":
					overlay = ""
				else:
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
			_on_right_click()


func _mouse_tile() -> Vector2i:
	if battle == null:
		return Vector2i(-1, -1)
	var m := get_local_mouse_position() - map_origin
	if m.x < 0 or m.y < 0:
		return Vector2i(-1, -1)
	var t := Vector2i(int(m.x / Kit.TILE), int(m.y / Kit.TILE))
	return t if battle.in_bounds(t) else Vector2i(-1, -1)


func _on_click() -> void:
	if state == "dialogue":
		_advance_dialogue()
		return
	if overlay != "" and overlay != "system":
		overlay = ""
		queue_redraw()
		return
	var mp := get_local_mouse_position()
	for b in _buttons():
		if b["rect"].has_point(mp):
			if b.get("enabled", true):
				_on_button(b["id"])
			return
	if overlay == "system":
		overlay = ""
		queue_redraw()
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


## 右鍵：有視窗就關閉；平常點單位看能力、點空地開系統選單；其他狀態是返回。
func _on_right_click() -> void:
	if state == "dialogue":
		return
	if overlay != "":
		overlay = ""
	elif state == "select" and battle != null:
		var u = battle.unit_at(_mouse_tile())
		if u != null:
			status_unit = u
			overlay = "status"
		else:
			overlay = "system"
	else:
		_on_cancel()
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
				_open_menu(DB.SKILLS[current_skill]["kind"])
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


func _commit_move() -> void:
	var dest: Vector2i = selected.pos
	selected.pos = move_origin
	selected.moved_this_turn = moved_before
	_face(selected, dest)
	battle.move_unit(selected, dest)


func _on_button(id: String) -> void:
	match id:
		"new_game":
			flow.new_game(0)
			start_stage(0)
			return
		"stage2":
			flow.new_game(1)
			start_stage(1)
			return
		"retry":
			start_stage(flow.index)
			return
		"to_title":
			battle = null
			state = "title"
		"continue":
			continue_after_win()
			return
		"end_turn":
			overlay = ""
			end_player_turn()
			return
		"goal", "roster", "log":
			overlay = id
		"toggle_fast":
			fast = not fast
		"close":
			overlay = ""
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
				target_tiles = battle.tiles_in_range(selected.pos, DB.SKILLS[current_skill]["range"])
				state = "target"
			elif id.begins_with("item:"):
				current_item = id.substr(5)
				target_mode = "item"
				target_list = battle.item_targets(selected, current_item)
				target_tiles = battle.tiles_in_range(selected.pos, DB.ITEMS[current_item]["range"])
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
	state = "busy"
	_prime_fx()
	await play_fx()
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
			if overlay == "system":
				var labels := [["end_turn", "結束回合"], ["roster", "部隊一覽"], ["goal", "勝利條件"], ["log", "戰鬥紀錄"],
					["toggle_fast", "電腦行動加速：" + ("開" if fast else "關")], ["close", "關閉"]]
				for i in labels.size():
					out.append({"rect": Rect2(530, 196 + i * 54, 220, 44), "id": labels[i][0], "label": labels[i][1],
						"enabled": labels[i][0] != "end_turn" or battle.phase == "player"})
			elif overlay == "":
				out.append({"rect": Hud.GOAL_BUTTON, "id": "goal", "label": "勝利條件"})
		"menu":
			var entries := ActionMenu.entries(self)
			var base := ActionMenu.origin(self, entries.size())
			for i in entries.size():
				var e: Dictionary = entries[i]
				out.append({"rect": Rect2(base + Vector2(0, i * Kit.MENU_H), Vector2(Kit.MENU_W + (60 if menu_kind != "action" else 0), Kit.MENU_H - 2)),
					"id": e["id"], "label": e["label"], "enabled": e["enabled"]})
	return out


# ================================================================ 演出

func _reset_anim() -> void:
	anim_hp.clear()
	anim_offset.clear()
	anim_flash.clear()
	ghosts.clear()
	facing.clear()
	popups.clear()


func _face(u, dest: Vector2i) -> void:
	if dest.x != u.pos.x:
		facing[u] = dest.x < u.pos.x


func is_flipped(u) -> bool:
	return facing.get(u, u.side != "player")


## 行動剛結算完、還沒畫出來之前：先把血條停在演出前的數值，被擊敗的單位先留在畫面上。
func _prime_fx() -> void:
	for e in battle.fx:
		match e["type"]:
			"strike", "skill":
				var who = e["d"] if e["type"] == "strike" else e["t"]
				if e.has("hp_from") and not anim_hp.has(who):
					anim_hp[who] = float(e["hp_from"])
			"defeat":
				ghosts[e["u"]] = 1.0


func play_fx() -> void:
	var list: Array = battle.fx.duplicate()
	battle.fx.clear()
	for e in list:
		match e["type"]:
			"strike":
				await _anim_strike(e)
			"skill":
				await _anim_skill(e)
			"defeat":
				await _tween(0.4, func(x): ghosts[e["u"]] = 1.0 - x)
				ghosts.erase(e["u"])
	anim_hp.clear()
	anim_offset.clear()
	anim_flash.clear()
	ghosts.clear()


func _anim_strike(e: Dictionary) -> void:
	var a = e["a"]
	var d = e["d"]
	_face(a, d.pos)
	if e["counter"]:
		popup(a.pos, "反擊", Color("ffb050"), 18)
		await _pause(0.25)
	var dir := Vector2(d.pos - a.pos).normalized() * 16.0
	await _tween(0.12, func(x): anim_offset[a] = dir * x)
	if e["miss"]:
		popup(d.pos, "閃避", Color("a0d8ff"), 18)
		await _tween(0.12, func(x): anim_offset[a] = dir * (1.0 - x); anim_offset[d] = dir.orthogonal().normalized() * 10.0 * sin(x * PI))
		anim_offset.erase(d)
	else:
		if e["crit"]:
			popup(d.pos, "爆擊！", Color("ffe066"), 20, -22.0)
		popup(d.pos, str(e["dmg"]), Color("ffffff") if not e["crit"] else Color("ffe066"), 26 if e["crit"] else 22)
		var hp_from: float = e["hp_from"]
		var hp_to: float = e["hp_to"]
		await _tween(0.3, func(x):
			anim_offset[a] = dir * (1.0 - minf(1.0, x * 2.0))
			anim_flash[d] = 1.0 - x
			anim_hp[d] = lerpf(hp_from, hp_to, x))
		anim_flash.erase(d)
	anim_offset.erase(a)
	await _pause(0.12)


func _anim_skill(e: Dictionary) -> void:
	var a = e["a"]
	var t = e["t"]
	if t != a:
		_face(a, t.pos)
	popup(a.pos, e["name"], Color("d8b8ff"), 18)
	await _pause(0.3)
	match e["effect"]:
		"damage":
			popup(t.pos, str(e["amount"]), Color("e0c8ff"), 22)
		"heal":
			popup(t.pos, "+%d" % e["amount"], Color("8ff08f"), 22)
	if e.has("hp_from"):
		var hp_from: float = e["hp_from"]
		var hp_to: float = e["hp_to"]
		await _tween(0.35, func(x):
			anim_flash[t] = 1.0 - x
			anim_hp[t] = lerpf(hp_from, hp_to, x))
	else:
		await _tween(0.35, func(x): anim_flash[t] = 1.0 - x)
	anim_flash.erase(t)
	await _pause(0.12)


func popup(tile: Vector2i, text: String, color: Color, size := 22, dy := 0.0) -> void:
	popups.append({"tile": tile, "text": text, "color": color, "size": size, "dy": dy,
		"t0": Time.get_ticks_msec(), "dur": 0.9 * (0.4 if fast else 1.0)})


func _show_banner(side: String) -> void:
	banner_text = "第 %d 回合　%s" % [battle.turn, Hud.PHASE_NAMES.get(side, "")]
	var dur := 0.9 * (0.4 if fast else 1.0)
	banner_until = Time.get_ticks_msec() + int(dur * 1000.0)
	queue_redraw()
	await get_tree().create_timer(dur).timeout


func _tween(dur: float, f: Callable) -> void:
	if fast:
		dur *= 0.4
	var t0 := Time.get_ticks_msec()
	while true:
		var x := clampf((Time.get_ticks_msec() - t0) / (dur * 1000.0), 0.0, 1.0)
		f.call(x)
		queue_redraw()
		if x >= 1.0:
			break
		await get_tree().process_frame


# ================================================================ 繪圖

func _draw() -> void:
	var k = kit
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("17171d"))
	match state:
		"title":
			Screens.draw_title(k, self)
			Screens.draw_buttons(k, self)
			return
		"ending":
			Screens.draw_center_text(k, self, "原型試玩結束", "感謝試玩！第 3 關「反出五關」之後的內容製作中。", Color("e8d9a8"))
			Screens.draw_buttons(k, self)
			return
	if battle == null:
		return
	MapView.draw_map(k, self)
	MapView.draw_highlights(k, self)
	MapView.draw_units(k, self)
	MapView.draw_hover(k, self)
	Hud.draw_popups(k, self)
	if state not in ["dialogue", "result"]:
		Hud.draw_turn_bar(k, self)
		Hud.draw_terrain(k, self)
		Hud.draw_hint(k, self)
		if overlay == "" and state != "busy":
			Hud.draw_unit_info(k, self)
	Hud.draw_banner(k, self)
	if state == "menu":
		Screens.draw_buttons(k, self)
	elif state in ["select", "inspect"]:
		if overlay == "system":
			Windows.draw_system(k, self)
		Screens.draw_buttons(k, self)
	match overlay:
		"status":
			Windows.draw_status(k, self, status_unit)
		"roster":
			Windows.draw_roster(k, self)
		"log":
			Windows.draw_log(k, self)
		"goal":
			Windows.draw_goal(k, self)
	if state == "dialogue":
		DialogueBox.draw(k, self)
	if state == "result":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		var win: bool = battle.result == "win"
		Screens.draw_center_text(k, self, "勝利！" if win else "敗北……", battle.result_reason, Color("f2d36b") if win else Color("e06a5f"))
		Screens.draw_buttons(k, self)
