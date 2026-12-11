extends RefCounted
## 劇情對話框。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")


static func draw(k, s) -> void:
	if s.dialogue.is_empty():
		return
	var line: Array = s.dialogue[0]
	var box := Rect2(24, 500, 912, 160)
	if s.battle == null:
		box = Rect2(184, 500, 912, 160)
	k.ci.draw_rect(box, Color(0.08, 0.07, 0.06, 0.92))
	k.ci.draw_rect(box, Color("c9a85c"), false, 2)
	k.text(box.position + Vector2(20, 34), line[0], 22, Color("f2d36b"))
	k.wrapped(box.position + Vector2(20, 68), line[1], box.size.x - 40, 19, Color.WHITE)
	k.text(box.position + Vector2(box.size.x - 150, box.size.y - 12), "點擊或空白鍵繼續 ▶", 13, Color("a09070"))
