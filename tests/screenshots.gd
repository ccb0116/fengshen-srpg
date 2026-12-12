extends SceneTree
## 截圖檢查（需要顯示環境，例如 xvfb-run）：
## xvfb-run godot --path . --rendering-driver opengl3 -s tests/screenshots.gd -- <輸出資料夾>

var out_dir := "user://shots"
var main


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	run()


func shot(name: String) -> void:
	main.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func skip_dialogue() -> void:
	var n := 0
	while main.state == "dialogue" and n < 50:
		main._advance_dialogue()
		n += 1
		await process_frame


func wait_select() -> void:
	var n := 0
	while main.state != "select" and n < 600:
		n += 1
		await process_frame


func run() -> void:
	await process_frame
	await shot("01_title")
	main._on_button("new_game")
	await process_frame
	await shot("02_intro_dialogue")
	await skip_dialogue()
	await create_timer(0.3).timeout
	await shot("03_turn_banner")
	await wait_select()
	await shot("04_goal_window")
	main.overlay = ""
	var b = main.battle
	main.hover = Vector2i(6, 8)
	await shot("05_stage1_select")
	main._select(b.get_unit("jiang"))
	await shot("06_stage1_move")
	b.get_unit("jiang").pos = Vector2i(8, 4)
	main._open_menu("action")
	await shot("07_action_menu")
	main._open_menu("spell")
	await shot("08_spell_menu")
	main._on_button("skill:zhaoyao")
	main.hover = Vector2i(10, 1)
	await shot("09_target_zhaoyao")
	main._on_cancel()
	main._on_cancel()
	main._on_cancel()
	main._on_cancel()
	main.status_unit = b.get_unit("jiang")
	main.overlay = "status"
	await shot("10_status_window")
	main.overlay = "system"
	await shot("11_system_menu")
	main.overlay = ""
	# 第 2 關：攻擊演出
	main.flow.new_game(1)
	main.start_stage(1)
	await process_frame
	await skip_dialogue()
	await wait_select()
	main.overlay = ""
	var b2 = main.battle
	main.hover = Vector2i(16, 6)
	await shot("12_stage2_hover")
	var nan = b2.get_unit("nangong")
	main._select(nan)
	nan.pos = Vector2i(7, 6)
	main._open_menu("action")
	main._on_button("attack")
	main.hover = Vector2i(8, 6)
	await shot("13_attack_preview")
	main._execute_target(b2.unit_at(Vector2i(8, 6)))
	await create_timer(0.2).timeout
	await shot("14_attack_anim")
	await create_timer(0.5).timeout
	await shot("15_attack_anim2")
	await wait_select()
	main.overlay = "roster"
	await shot("16_roster")
	main.overlay = ""
	# 表情
	main.dialogue = [["姜子牙（怒）", "表情測試：怒"], ["琵琶精（笑）", "表情測試：笑"]]
	main.state = "dialogue"
	await shot("17_dialogue_angry")
	main.dialogue.pop_front()
	await shot("18_dialogue_smile")
	quit(0)
