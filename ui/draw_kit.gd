extends RefCounted
## 繪圖工具：版面常數、陣營顏色、字型與文字繪製。
## 各畫面模組都透過它畫到主畫面（ci）上。

const TILE := 48
const MAP_AREA := Vector2(960, 672)
const PANEL_X := 972.0
const PANEL_W := 296.0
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
