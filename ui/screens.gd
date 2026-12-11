extends RefCounted
## 標題、結算等全畫面文字，以及按鈕。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")


static func draw_title(k, s) -> void:
	k.text(Vector2(0, 230), "封神榜戰棋", 64, Color("f2d36b"), HORIZONTAL_ALIGNMENT_CENTER, 1280)
	k.text(Vector2(0, 290), "第一章　西岐保衛戰（原型）", 24, Color("d8d0c0"), HORIZONTAL_ALIGNMENT_CENTER, 1280)
	k.text(Vector2(0, 680), "操作：左鍵選擇／確定　右鍵或 Esc 取消　空白鍵推進對話　F 切換電腦行動加速", 15, Color("9a958a"), HORIZONTAL_ALIGNMENT_CENTER, 1280)


static func draw_center_text(k, s, title: String, sub: String, color: Color) -> void:
	k.text(Vector2(0, 300), title, 56, color, HORIZONTAL_ALIGNMENT_CENTER, 1280)
	k.text(Vector2(0, 350), sub, 22, Color("e0e0e0"), HORIZONTAL_ALIGNMENT_CENTER, 1280)


static func draw_buttons(k, s) -> void:
	var mp: Vector2 = s.get_local_mouse_position()
	for b in s._buttons():
		var r: Rect2 = b["rect"]
		var enabled: bool = b.get("enabled", true)
		var col := Color("3b3b4a")
		if enabled and r.has_point(mp):
			col = Color("5a5a75")
		if not enabled:
			col = Color("2a2a30")
		k.ci.draw_rect(r, col)
		k.ci.draw_rect(r, Color("8a8070"), false, 1)
		k.text(Vector2(r.position.x, r.position.y + r.size.y / 2 + 6), b["label"], 16,
			Color.WHITE if enabled else Color("707070"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
