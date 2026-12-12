extends RefCounted
## 資料載入：讀取 data/ 底下的數值表（CSV）、關卡（JSON）與劇情（文字檔）。
## 第一次使用時自動載入，之後從快取取用。填錯的地方會在 Godot 輸出視窗顯示錯誤。

const TABLE_DIR := "res://data/tables/"
const STAGE_DIR := "res://data/stages/"
const STORY_DIR := "res://data/story/"
const IMPASSABLE := 99

static var TERRAIN := {}
static var CLASSES := {}
static var SKILLS := {}
static var PASSIVES := {}
static var ITEMS := {}
static var CHARACTERS := {}
static var TEMPLATES := {}
static var PORTRAITS := {}
static var _loaded := false
static var _stage_cache := {}


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	for r in _read_csv("terrain.csv"):
		TERRAIN[r["符號"]] = {
			"id": r["id"], "name": r["名稱"], "color": Color(r["顏色"]),
			"cost": {"foot": int(r["步行"]), "infantry": int(r["步將"]), "cavalry": int(r["騎兵"]), "fly": int(r["飛行"]), "dig": int(r["遁地"])},
			"def": float(r["減傷"]), "avoid": int(r["迴避"]), "heal": float(r["回復"]),
		}
	for r in _read_csv("classes.csv"):
		CLASSES[r["兵種"]] = {"move": int(r["移動力"]), "move_type": r["移動類型"], "range": [int(r["最小射程"]), int(r["最大射程"])]}
	for r in _read_csv("skills.csv"):
		SKILLS[r["id"]] = {
			"name": r["名稱"], "kind": r["種類"], "effect": r["效果"], "power": int(r["威力"]),
			"range": [int(r["最小距離"]), int(r["最大距離"])], "mp": int(r["MP"]), "hp": int(r["HP"]),
			"target": r["對象"], "bonus_tags": _list(r["加成對象"]),
			"bonus": float(r["加成倍率"]) if r["加成倍率"] != "" else 1.0, "desc": r["說明"],
		}
	for r in _read_csv("passives.csv"):
		PASSIVES[r["id"]] = {
			"name": r["名稱"], "desc": r["說明"], "effect": r["效果"], "value": float(r["數值"]),
			"radius": int(r["範圍"]), "include_self": int(r["含自己"]) == 1,
		}
	for r in _read_csv("items.csv"):
		ITEMS[r["id"]] = {"name": r["名稱"], "heal": int(r["回復"]), "range": [int(r["最小距離"]), int(r["最大距離"])], "desc": r["說明"]}
	for r in _read_csv("characters.csv"):
		var c := _unit_row(r)
		c["growth"] = {"hp": int(r["成長HP"]), "mp": int(r["成長MP"]), "atk": int(r["成長武"]), "mag": int(r["成長法"]),
			"def": int(r["成長體"]), "spd": int(r["成長速"]), "luk": int(r["成長運"])}
		c["lord"] = int(r["主君"]) == 1
		CHARACTERS[r["id"]] = c
	for r in _read_csv("enemies.csv"):
		var e := _unit_row(r)
		e["exp"] = int(r["擊敗經驗"])
		TEMPLATES[r["id"]] = e
	for r in _read_csv("portraits.csv"):
		PORTRAITS[r["名字"]] = {"skin": Color(r["膚色"]), "hair": Color(r["髮色"]), "hat": r["頭飾"], "beard": r["鬍子"], "cloth": Color(r["衣色"])}
	_validate()


static func _unit_row(r: Dictionary) -> Dictionary:
	return {
		"name": r["名稱"], "short": r["簡稱"], "cls": r["兵種"],
		"hp": int(r["HP"]), "mp": int(r["MP"]), "atk": int(r["武"]), "mag": int(r["法"]),
		"def": int(r["體"]), "spd": int(r["速"]), "luk": int(r["運"]),
		"spells": _list(r["法術"]), "treasures": _list(r["法寶技"]), "passives": _list(r["被動"]), "tags": _list(r["屬性"]),
	}


static func _list(s: String) -> Array:
	var out: Array = []
	for part in s.split("|", false):
		if part.strip_edges() != "":
			out.append(part.strip_edges())
	return out


## 讀 CSV（第一列為欄位名稱），回傳每列一個 Dictionary。可用 Excel 存成「CSV UTF-8」。
static func _read_csv(file_name: String) -> Array:
	var rows: Array = []
	var f := FileAccess.open(TABLE_DIR + file_name, FileAccess.READ)
	if f == null:
		push_error("找不到數值表：" + file_name)
		return rows
	var header := f.get_csv_line()
	if header.size() > 0:
		header[0] = header[0].trim_prefix("﻿")
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() == 0 or (line.size() == 1 and line[0].strip_edges() == ""):
			continue
		var row := {}
		for i in header.size():
			row[header[i].strip_edges()] = line[i].strip_edges() if i < line.size() else ""
		rows.append(row)
	return rows


static func _validate() -> void:
	for table in [CHARACTERS, TEMPLATES]:
		for id in table:
			var d: Dictionary = table[id]
			if not CLASSES.has(d["cls"]):
				push_error("%s 的兵種「%s」不存在於 classes.csv" % [id, d["cls"]])
			for sid in d["spells"] + d["treasures"]:
				if not SKILLS.has(sid):
					push_error("%s 的技能「%s」不存在於 skills.csv" % [id, sid])
			for pid in d["passives"]:
				if not PASSIVES.has(pid):
					push_error("%s 的被動「%s」不存在於 passives.csv" % [id, pid])


# ---------------------------------------------------------------- 關卡

static func stage_ids() -> Array:
	var ids: Array = []
	var f := FileAccess.open(STAGE_DIR + "stage_list.txt", FileAccess.READ)
	if f == null:
		push_error("找不到 stage_list.txt")
		return ids
	for line in f.get_as_text().split("\n"):
		var t := line.strip_edges()
		if t != "" and not t.begins_with("#"):
			ids.append(t)
	return ids


## 取得關卡資料：地圖、單位、事件，並把劇情段落名稱換成實際對話。
static func stage(id: String) -> Dictionary:
	ensure()
	if _stage_cache.has(id):
		return _stage_cache[id]
	var text := FileAccess.get_file_as_string(STAGE_DIR + id + ".json")
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("關卡檔 %s.json 格式錯誤" % id)
		return {}
	var st: Dictionary = _normalize(parsed)
	var story := load_story(id)
	st["intro"] = story.get("開場", [])
	st["outro"] = story.get("結尾", [])
	for ev in st.get("events", []):
		for act in ev["actions"]:
			if act.has("dialogue") and typeof(act["dialogue"]) == TYPE_STRING:
				var key: String = act["dialogue"]
				if not story.has(key):
					push_error("關卡 %s 找不到劇情段落 [%s]" % [id, key])
				act["dialogue"] = story.get(key, [])
	for u in st.get("units", []):
		if not TEMPLATES.has(u["tpl"]):
			push_error("關卡 %s 的敵兵範本「%s」不存在於 enemies.csv" % [id, u["tpl"]])
	_stage_cache[id] = st
	return st


## JSON 數字一律是小數；整數值轉回 int，座標 [x, y] 轉成 Vector2i。
static func _normalize(v, key := ""):
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floor(v) else v
		TYPE_ARRAY:
			if (key == "pos" or key == "tile") and v.size() == 2:
				return Vector2i(int(v[0]), int(v[1]))
			var arr: Array = []
			for x in v:
				arr.append(_normalize(x))
			return arr
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _normalize(v[k], k)
			return d
	return v


## 劇情檔：[段落名稱] 開始一段，每行「說話者：台詞」，# 開頭為註解。
static func load_story(id: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(STORY_DIR + id + ".txt", FileAccess.READ)
	if f == null:
		return out
	var section := ""
	for raw in f.get_as_text().split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			section = line.substr(1, line.length() - 2)
			out[section] = []
			continue
		var idx := line.find("：")
		if idx < 0:
			idx = line.find(":")
		if idx < 0 or section == "":
			push_error("劇情檔 %s 格式錯誤：%s" % [id, line])
			continue
		out[section].append([line.substr(0, idx), line.substr(idx + 1)])
	return out
