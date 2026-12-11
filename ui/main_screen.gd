extends Node2D
## 主畫面：狀態、滑鼠鍵盤操作、回合流程的串接。
## 實際繪製交給 ui/ 底下的各模組；關卡順序與隊伍交給 flow/game_flow.gd。

const DB = preload("res://data/db.gd")
const AI = preload("res://core/ai.gd")
const GameFlow = preload("res://flow/game_flow.gd")
const Kit = preload("res://ui/draw_kit.gd")
const MapView = preload("res://ui/battle/map_view.gd")
const SidePanel = preload("res://ui/battle/side_panel.gd")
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


func _ready() -> void:
	kit = Kit.new(self)
	RenderingServer.set_default_clear_color(Color("17171d"))
	queue_redraw()


# ================================================================ 流程

func start_stage(i: int) -> void:
	flow.index = i
	battle = flow.create_battle()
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
		floorf((Kit.MAP_AREA.x - battle.width * Kit.TILE) / 2.0),
		floorf((Kit.MAP_AREA.y - battle.height * Kit.TILE) / 2.0))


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
	var t := Vector2i(int(m.x / Kit.TILE), int(m.y / Kit.TILE))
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
				out.append({"rect": Rect2(Kit.PANEL_X, 548, Kit.PANEL_W, 40), "id": "end_turn", "label": "結束回合"})
		"menu":
			var entries := ActionMenu.entries(self)
			var base := ActionMenu.origin(self, entries.size())
			for i in entries.size():
				var e: Dictionary = entries[i]
				out.append({"rect": Rect2(base + Vector2(0, i * Kit.MENU_H), Vector2(Kit.MENU_W + (60 if menu_kind != "action" else 0), Kit.MENU_H - 2)),
					"id": e["id"], "label": e["label"], "enabled": e["enabled"]})
	return out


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
	SidePanel.draw_panel(k, self)
	SidePanel.draw_hint_bar(k, self)
	if state == "menu":
		Screens.draw_buttons(k, self)
	elif state in ["select", "inspect"]:
		Screens.draw_buttons(k, self)
	if state == "dialogue":
		DialogueBox.draw(k, self)
	if state == "result":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		var win: bool = battle.result == "win"
		Screens.draw_center_text(k, self, "勝利！" if win else "敗北……", battle.result_reason, Color("f2d36b") if win else Color("e06a5f"))
		Screens.draw_buttons(k, self)
