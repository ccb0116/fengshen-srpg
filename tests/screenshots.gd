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


func run() -> void:
	await process_frame
	await shot("01_title")
	main._on_button("new_game")
	await process_frame
	await shot("02_intro_dialogue")
	await skip_dialogue()
	await process_frame
	var b = main.battle
	main.hover = Vector2i(6, 8)
	await shot("03_stage1_select")
	main._select(b.get_unit("jiang"))
	await shot("04_stage1_move")
	b.get_unit("jiang").pos = Vector2i(8, 4)
	main._open_menu("action")
	await shot("05_action_menu")
	main._open_menu("spell")
	await shot("06_spell_menu")
	main._on_button("skill:zhaoyao")
	main.hover = Vector2i(10, 1)
	await shot("07_target_zhaoyao")
	# 跳到第 2 關
	main.flow.new_game(1)
	main.start_stage(1)
	await process_frame
	await shot("08_stage2_intro")
	await skip_dialogue()
	main.hover = Vector2i(16, 6)
	await shot("09_stage2_map")
	var nan = main.battle.get_unit("nangong")
	main._select(nan)
	nan.pos = Vector2i(7, 6)
	main._open_menu("action")
	await shot("10_stage2_menu")
	quit(0)
