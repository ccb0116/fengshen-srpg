extends RefCounted
## 繪圖工具：版面常數、陣營顏色、字型與文字繪製。
## 各畫面模組都透過它畫到主畫面（ci）上。

const TILE := 48
const MAP_AREA := Vector2(1280, 720)   # 地圖顯示範圍＝整個畫面
const MENU_W := 150.0
const MENU_H := 34.0

const SIDE_COLORS := {
	"player": Color("3d6fd8"),
	"guest": Color("2f9e5b"),
	"enemy": Color("c8423b"),
	"npc": Color("9a9a9a"),
	"neutral": Color("d0a52c"),
}

const SIDE_NAMES := {"player": "我軍", "guest": "友軍", "enemy": "敵軍", "npc": "平民", "neutral": "中立"}

var ci: CanvasItem
var font: Font


func _init(canvas: CanvasItem) -> void:
	ci = canvas
	font = make_font()


static func make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft JhengHei", "Microsoft JhengHei UI", "Microsoft YaHei",
		"PingFang TC", "Heiti TC", "Noto Sans CJK TC", "Noto Sans TC",
		"Noto Sans CJK JP", "WenQuanYi Zen Hei", "sans-serif",
	])
	return f


func text(pos: Vector2, s: String, size := 16, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(font, pos, s, align, width, size, color)


func wrapped(pos: Vector2, s: String, width: float, size := 15, color := Color.WHITE, max_lines := -1) -> void:
	ci.draw_multiline_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, max_lines, color,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND)


## 半透明深色小視窗
func panel(r: Rect2, alpha := 0.88) -> void:
	ci.draw_rect(r, Color(0.08, 0.08, 0.11, alpha))
	ci.draw_rect(r, Color("8a8070"), false, 1)


## 數值條：標籤、條、數字
func bar(pos: Vector2, label: String, v: float, mx: int, col: Color, w := 120.0) -> void:
	text(pos + Vector2(0, 13), label, 13, Color("d0d0d0"))
	var r := Rect2(pos + Vector2(28, 3), Vector2(w, 11))
	ci.draw_rect(r, Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v / maxf(1.0, float(mx)), 0.0, 1.0), r.size.y)), col)
	text(pos + Vector2(w + 36, 13), "%d / %d" % [roundi(v), mx], 13, Color.WHITE)
