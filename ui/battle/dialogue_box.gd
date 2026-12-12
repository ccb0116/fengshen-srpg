extends RefCounted
## 劇情對話框：左側頭像、說話者名字、台詞。
## 劇情檔寫成「姜子牙（怒）：台詞」就會換成該表情（正常、怒、笑、驚、哀）。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")
const Portraits = preload("res://ui/art/portraits.gd")


## 「姜子牙（怒）」→ ["姜子牙", "怒"]
static func parse_speaker(raw: String) -> Array:
	var i := raw.find("（")
	if i > 0 and raw.ends_with("）"):
		return [raw.substr(0, i), raw.substr(i + 1, raw.length() - i - 2)]
	return [raw, "正常"]


static func draw(k, s) -> void:
	if s.dialogue.is_empty():
		return
	var line: Array = s.dialogue[0]
	var sp := parse_speaker(line[0])
	var box := Rect2(140, 516, 1000, 180)
	k.ci.draw_rect(box, Color(0.08, 0.07, 0.06, 0.94))
	k.ci.draw_rect(box, Color("c9a85c"), false, 2)
	var tx := box.position.x + 24
	if Portraits.has_portrait(sp[0]):
		var pr := Rect2(box.position + Vector2(20, 42), Vector2(96, 96))
		k.ci.draw_rect(pr, Color("2a2622"))
		k.ci.draw_texture_rect(Portraits.texture(sp[0], sp[1]), pr, false)
		k.ci.draw_rect(pr, Color("8a8070"), false, 1)
		tx = pr.end.x + 24
	k.text(Vector2(tx, box.position.y + 38), sp[0], 22, Color("f2d36b"))
	k.wrapped(Vector2(tx, box.position.y + 74), line[1], box.end.x - tx - 24, 19, Color.WHITE)
	k.text(box.position + Vector2(box.size.x - 150, box.size.y - 12), "點擊或空白鍵繼續 ▶", 13, Color("a09070"))
