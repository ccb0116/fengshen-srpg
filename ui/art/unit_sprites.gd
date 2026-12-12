extends RefCounted
## 原型用的人物像素小圖：16×16，依兵種選圖案、依陣營上色，畫面放大 3 倍成 48×48。
## 之後換正式美術時，只要改成讀圖檔即可，呼叫端不用動。

const SIZE := 16

## 每格一個字元：. 透明　o 輪廓　s 膚色　h 頭髮　c 頭盔帽子　e 白鬍　b 衣服（陣營色）　d 衣服暗部
## w 金屬　y 木頭　g 金色　l 褲子　k 眼睛　r 馬　R 馬腳　m 馬鬃　p 妖怪膚色
const TEMPLATES := {
	"軍師": [
		".....ccc........",
		".....ccc....g...",
		"....ccccc...y...",
		"....hssss...y...",
		"....hsssk...y...",
		"....hssss...y...",
		".....eee...sy...",
		"....beeebbbby...",
		"...bbbeebb..y...",
		"...bsbebbb..y...",
		"...bbbbbbb..y...",
		"...dbbbbbd..y...",
		"...dddddddd.y...",
		"...dddddddd.y...",
		"....oo..oo..y...",
		"................",
	],
	"步將": [
		"......g.....w...",
		".....ccc....w...",
		"....ccccc...y...",
		"....chssc...y...",
		"....hsssk...y...",
		"....hssss...y...",
		".....ss.....y...",
		"....bbbbbbbsy...",
		"...bbbddbb..y...",
		"...sbbddbb..y...",
		"...bbbbbbb..y...",
		"....dddddd..y...",
		"....ll..ll..y...",
		"....ll..ll..y...",
		"...ooo..ooo.y...",
		"................",
	],
	"騎將": [
		".....g......w...",
		"....ccc.....w...",
		"...ccccc....y...",
		"...chssc....y...",
		"...hsssk....y...",
		"....ss......y...",
		"...bbbbbbs..y...",
		"...bbddbb...y.mm",
		"..rrrldrrrrry.mr",
		".rrrrrrrrrrrrrrk",
		".rrrrrrrrrrrrr..",
		"..rrrrrrrrrrr...",
		"..RR.RR...RR.RR.",
		"..R..R....R..R..",
		"..o..o....o..o..",
		"................",
	],
	"仙術": [
		"......hh........",
		".....hhhh.......",
		"....hhhhhh......",
		"....hssss...w...",
		"....hsssk...w...",
		"....hssss...w...",
		".....ss.....w...",
		"....bbbbbbb.w...",
		"...bbbbbbbbsg...",
		"...sbbbbbbb.....",
		"...bbbbbbbb.....",
		"...dbbbbbbd.....",
		"...dddddddd.....",
		"...dddddddd.....",
		"....oo..oo......",
		"................",
	],
	"弓兵": [
		"................",
		".....hhhh.......",
		"....hhhhhh......",
		"....ccccccc.....",
		"....hsssk...y...",
		"....hssss...wy..",
		".....ss.....w.y.",
		"....bbbbbbbsw.y.",
		"...bbbddbb..w.y.",
		"...sbbddbb..w.y.",
		"...bbbbbbb..wy..",
		"....dddddd..y...",
		"....ll..ll......",
		"....ll..ll......",
		"...ooo..ooo.....",
		"................",
	],
	"妖": [
		"...g......g.....",
		"...gg....gg.....",
		"....hhhhhh......",
		"...hhpppph......",
		"....hpppk.......",
		"....hpppp.......",
		".....pp.........",
		"...bbbbbbbbp....",
		"..pbbbddbb.pp...",
		".pp.bbddbb......",
		"....bbbbbb......",
		"....dddddd......",
		"....ll..ll......",
		"....ll..ll......",
		"...ppp..ppp.....",
		"................",
	],
	"平民": [
		"......hh........",
		".....hhhh.......",
		"....hhhhhh......",
		"....hssssh......",
		"....hsssk.......",
		"....hssss.......",
		".....ss.........",
		"....bbbbbb......",
		"...bbbbbbbb.....",
		"...sbbbbbbs.....",
		"...bbbbbbbb.....",
		"...dbbbbbbd.....",
		"...dddddddd.....",
		"...dddddddd.....",
		"....oo..oo......",
		"................",
	],
}

const HAT_COLORS := {"軍師": Color("3a3a4a"), "步將": Color("8a8f99"), "騎將": Color("9a8a5a"), "弓兵": Color("a83a2a")}

static var _cache := {}
static var _files := {}

const ART_DIR := "res://art/units/"


## 美術完成的人物圖：art/units/名字_待機1.png、名字_待機2.png（面向右）。沒有檔案時回傳 null。
static func file_texture(unit_name: String, frame: int) -> Texture2D:
	var path := "%s%s_待機%d.png" % [ART_DIR, unit_name, frame]
	if not _files.has(path):
		_files[path] = load(path) if ResourceLoader.exists(path) else null
		if _files[path] == null and frame == 2:
			_files[path] = file_texture(unit_name, 1)
	return _files[path]


## cls：兵種；body：衣服顏色（陣營色）；flip：true 代表面向左
static func texture(cls: String, body: Color, flip: bool) -> Texture2D:
	var key := "%s|%s|%s" % [cls, body.to_html(), flip]
	if _cache.has(key):
		return _cache[key]
	var rows: Array = TEMPLATES.get(cls, TEMPLATES["步將"])
	var pal := {
		"o": Color("201a18"), "s": Color("e8c09a"), "h": Color("2a2018"), "c": HAT_COLORS.get(cls, Color("555555")),
		"e": Color("f0f0f0"), "b": body, "d": body.darkened(0.35), "w": Color("d8dde6"), "y": Color("8a5a2a"),
		"g": Color("e8c040"), "l": Color("3a3440"), "k": Color("101010"), "r": Color("8a5a34"),
		"R": Color("5a3a20"), "m": Color("2a1a10"), "p": Color("b088d0"),
	}
	if cls == "軍師":
		pal["h"] = Color("e6e6e6")
	if cls == "妖":
		pal["h"] = Color("4a2050")
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in SIZE:
		var row: String = rows[y] if y < rows.size() else ""
		for x in mini(SIZE, row.length()):
			var ch := row[x]
			if ch == "." or not pal.has(ch):
				continue
			img.set_pixel(SIZE - 1 - x if flip else x, y, pal[ch])
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
