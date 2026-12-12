extends RefCounted
## 原型用的像素頭像：32×32，依 data/tables/portraits.csv 的外觀設定組合，畫面放大 3 倍。
## 表情：正常、怒、笑、驚、哀。之後換正式美術時，改成讀圖檔即可。

const DB = preload("res://data/db.gd")
const SIZE := 32
const EXPRESSIONS := ["正常", "怒", "笑", "驚", "哀"]

static var _cache := {}


const ART_DIR := "res://art/portraits/"


static func _file(speaker: String, expr: String) -> String:
	return "%s%s_%s.png" % [ART_DIR, speaker, expr]


static func has_portrait(speaker: String) -> bool:
	DB.ensure()
	return DB.PORTRAITS.has(speaker) or ResourceLoader.exists(_file(speaker, "正常"))


## 優先讀美術完成的頭像 art/portraits/名字_表情.png；缺該表情就用「正常」；都沒有才用暫用像素圖。
static func texture(speaker: String, expr := "正常") -> Texture2D:
	DB.ensure()
	var key := speaker + "|" + expr
	if _cache.has(key):
		return _cache[key]
	for path in [_file(speaker, expr), _file(speaker, "正常")]:
		if ResourceLoader.exists(path):
			_cache[key] = load(path)
			return _cache[key]
	var p: Dictionary = DB.PORTRAITS.get(speaker, DB.PORTRAITS.get("士兵", {}))
	if p.is_empty():
		return null
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var skin: Color = p["skin"]
	var hair: Color = p["hair"]
	var cloth: Color = p["cloth"]
	var ink := Color("1a1412")
	var hat: String = p["hat"]
	var beard: String = p["beard"]
	# 肩膀與衣服
	_rect(img, 4, 25, 24, 7, cloth)
	_rect(img, 6, 24, 20, 1, cloth)
	_rect(img, 14, 25, 4, 3, cloth.darkened(0.3))
	_rect(img, 13, 22, 6, 3, skin.darkened(0.1))
	# 長髮（女性角色）在臉後面
	if hat in ["花飾", "髮髻"]:
		_rect(img, 8, 8, 16, 18, hair)
	# 臉
	_rect(img, 9, 8, 14, 15, skin)
	_rect(img, 10, 23, 12, 1, skin)
	_rect(img, 8, 13, 1, 5, skin.darkened(0.15))
	_rect(img, 23, 13, 1, 5, skin.darkened(0.15))
	# 頭髮
	_rect(img, 9, 6, 14, 4, hair)
	_rect(img, 8, 8, 2, 6, hair)
	_rect(img, 22, 8, 2, 6, hair)
	# 頭飾
	match hat:
		"道冠":
			_rect(img, 12, 0, 8, 7, Color("3a3a4a"))
			_rect(img, 11, 5, 10, 2, Color("3a3a4a"))
			_rect(img, 15, 1, 2, 2, Color("e8c040"))
		"王冠":
			_rect(img, 10, 3, 12, 3, Color("e8c040"))
			_rect(img, 10, 1, 2, 2, Color("e8c040"))
			_rect(img, 15, 0, 2, 3, Color("e8c040"))
			_rect(img, 20, 1, 2, 2, Color("e8c040"))
			_rect(img, 15, 4, 2, 1, Color("c83a3a"))
		"頭盔":
			_rect(img, 8, 3, 16, 6, Color("8a8f99"))
			_rect(img, 7, 8, 18, 2, Color("6a6f79"))
			_rect(img, 15, 0, 2, 3, Color("c83a3a"))
		"文士巾":
			_rect(img, 9, 3, 14, 5, Color("2a2a30"))
			_rect(img, 21, 5, 4, 2, Color("2a2a30"))
		"束髮":
			_rect(img, 14, 2, 4, 4, hair)
			_rect(img, 9, 7, 14, 1, Color("c83a3a"))
		"花飾":
			_rect(img, 9, 4, 14, 4, hair)
			_rect(img, 20, 4, 3, 3, Color("f08ab0"))
			_rect(img, 22, 6, 2, 2, Color("f0d0e0"))
		"髮髻":
			_rect(img, 12, 1, 8, 5, hair)
			_rect(img, 15, 2, 2, 1, Color("e8c040"))
	_face(img, expr, ink, skin, beard != "無")
	# 鬍子
	match beard:
		"長白鬍":
			_rect(img, 12, 20, 8, 3, Color("f0f0f0"))
			_rect(img, 13, 23, 6, 4, Color("f0f0f0"))
			_rect(img, 14, 27, 4, 3, Color("f0f0f0"))
			_rect(img, 11, 18, 3, 2, Color("f0f0f0"))
			_rect(img, 18, 18, 3, 2, Color("f0f0f0"))
		"短鬍":
			_rect(img, 12, 21, 8, 2, hair)
		"大鬍":
			_rect(img, 10, 19, 12, 4, hair)
			_rect(img, 11, 23, 10, 2, hair)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _face(img: Image, expr: String, ink: Color, skin: Color, bearded: bool) -> void:
	var white := Color("f4f4f4")
	var mouth_y := 19 if bearded else 20
	match expr:
		"怒":
			_rect(img, 11, 11, 2, 1, ink); _rect(img, 13, 12, 2, 1, ink)
			_rect(img, 19, 11, 2, 1, ink); _rect(img, 17, 12, 2, 1, ink)
			_rect(img, 12, 14, 2, 2, ink); _rect(img, 18, 14, 2, 2, ink)
			_rect(img, 14, mouth_y, 4, 1, ink); _rect(img, 13, mouth_y + 1, 1, 1, ink); _rect(img, 18, mouth_y + 1, 1, 1, ink)
		"笑":
			_rect(img, 11, 12, 4, 1, ink); _rect(img, 17, 12, 4, 1, ink)
			_rect(img, 11, 15, 1, 1, ink); _rect(img, 12, 14, 2, 1, ink); _rect(img, 14, 15, 1, 1, ink)
			_rect(img, 17, 15, 1, 1, ink); _rect(img, 18, 14, 2, 1, ink); _rect(img, 20, 15, 1, 1, ink)
			_rect(img, 13, mouth_y, 1, 1, ink); _rect(img, 14, mouth_y + 1, 4, 1, ink); _rect(img, 18, mouth_y, 1, 1, ink)
		"驚":
			_rect(img, 11, 10, 4, 1, ink); _rect(img, 17, 10, 4, 1, ink)
			_rect(img, 11, 13, 4, 3, white); _rect(img, 17, 13, 4, 3, white)
			_rect(img, 12, 14, 2, 1, ink); _rect(img, 18, 14, 2, 1, ink)
			_rect(img, 15, mouth_y, 2, 2, ink)
		"哀":
			_rect(img, 11, 12, 2, 1, ink); _rect(img, 13, 11, 2, 1, ink)
			_rect(img, 19, 12, 2, 1, ink); _rect(img, 17, 11, 2, 1, ink)
			_rect(img, 12, 14, 2, 2, ink); _rect(img, 18, 14, 2, 2, ink)
			_rect(img, 12, 16, 1, 1, Color("8ac0f0"))
			_rect(img, 14, mouth_y, 4, 1, ink); _rect(img, 13, mouth_y + 1, 1, 1, skin.darkened(0.4)); _rect(img, 18, mouth_y + 1, 1, 1, skin.darkened(0.4))
		_:
			_rect(img, 11, 12, 4, 1, ink); _rect(img, 17, 12, 4, 1, ink)
			_rect(img, 12, 14, 2, 2, ink); _rect(img, 18, 14, 2, 2, ink)
			_rect(img, 14, mouth_y, 4, 1, skin.darkened(0.45))


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)
