extends RefCounted
## 戰鬥中開啟的視窗：能力視窗、系統選單、部隊一覽、戰鬥紀錄、勝利條件。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")
const Portraits = preload("res://ui/art/portraits.gd")

const CLOSE_HINT := "點任意處或右鍵關閉"


static func _frame(k, r: Rect2, title: String) -> void:
	k.ci.draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.35))
	k.ci.draw_rect(r, Color(0.07, 0.065, 0.06, 0.96))
	k.ci.draw_rect(r, Color("c9a85c"), false, 2)
	if title != "":
		k.text(r.position + Vector2(20, 34), title, 20, Color("f2d36b"))


static func _close_hint(k, r: Rect2) -> void:
	k.text(Vector2(r.position.x, r.end.y - 12), CLOSE_HINT, 12, Color("a09070"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 16)


## 右鍵單位：頭像、能力、被動、法術與法寶技
static func draw_status(k, s, u) -> void:
	if u == null:
		return
	var r := Rect2(300, 130, 680, 440)
	_frame(k, r, "")
	var x := r.position.x + 24
	var y := r.position.y
	var npc: bool = u.shown_side() == "npc"
	var face_name: String = u.display_name()
	var tex := Portraits.texture(face_name if Portraits.has_portrait(face_name) else "士兵")
	var pr := Rect2(x, y + 24, 96, 96)
	k.ci.draw_rect(pr, Color("2a2622"))
	if tex != null:
		k.ci.draw_texture_rect(tex, pr, false)
	k.ci.draw_rect(pr, Color("8a8070"), false, 1)
	var tx := x + 116
	k.text(Vector2(tx, y + 52), u.display_name(), 26, Kit.SIDE_COLORS[u.shown_side()].lightened(0.35))
	k.text(Vector2(tx, y + 84), Kit.SIDE_NAMES[u.shown_side()] + ("" if npc else "　Lv %d" % u.lv), 16, Color("d0d0d0"))
	if u.disguised or npc:
		k.text(Vector2(tx, y + 112), "看起來只是普通的宮女……" if u.disguised else "平民", 15, Color("c0c0c0"))
		_close_hint(k, r)
		return
	k.text(Vector2(tx, y + 112), u.cls + ("　主君" if u.is_lord else ""), 15, Color("c0c0c0"))
	var by := y + 140
	k.bar(Vector2(x, by), "HP", float(u.hp), u.max_hp, Color("5ad15a"), 200)
	if u.max_mp > 0:
		k.bar(Vector2(x + 320, by), "MP", float(u.mp), u.max_mp, Color("5a9ae0"), 200)
	var sy := by + 48
	var stats := [["武", u.atk], ["法", u.mag], ["體", u.def], ["速", u.spd], ["運", u.luk]]
	for i in stats.size():
		k.text(Vector2(x + i * 120, sy), "%s %d" % [stats[i][0], stats[i][1]], 18, Color.WHITE)
	var ly := sy + 32
	if u.side == "player":
		k.text(Vector2(x, ly), "經驗 %d / 100" % u.xp, 14, Color("a0a0a0"))
		ly += 28
	for p in u.passives:
		k.text(Vector2(x, ly), "被動・%s：%s" % [DB.PASSIVES[p]["name"], DB.PASSIVES[p]["desc"]], 14, Color("e8d9a8"))
		ly += 22
	for sid in u.spells + u.treasures:
		var sk: Dictionary = DB.SKILLS[sid]
		var kind := "法術" if u.spells.has(sid) else "法寶技"
		var cost := "MP %d" % sk["mp"] + (" HP %d" % sk["hp"] if sk["hp"] > 0 else "")
		k.text(Vector2(x, ly), "%s・%s（%s）：%s" % [kind, sk["name"], cost, sk["desc"]], 14, Color("c8b8ff"))
		ly += 22
	_close_hint(k, r)


## 系統選單的底框（按鈕由主畫面的按鈕清單畫）
static func draw_system(k, s) -> void:
	_frame(k, Rect2(500, 140, 280, 404), "")
	k.text(Vector2(500, 178), "系統選單", 20, Color("f2d36b"), HORIZONTAL_ALIGNMENT_CENTER, 280)


static func draw_roster(k, s) -> void:
	var r := Rect2(240, 110, 800, 480)
	_frame(k, r, "部隊一覽")
	var x := r.position.x + 24
	var y := r.position.y + 70
	var cols := [0, 170, 260, 400, 540]
	var head := ["名字", "Lv", "HP", "MP", "狀態"]
	for i in head.size():
		k.text(Vector2(x + cols[i], y), head[i], 14, Color("a09070"))
	y += 30
	for side in ["player", "guest"]:
		for u in s.battle.units:
			if u.side != side:
				continue
			var st := "撤退" if not u.alive else ("已行動" if u.acted else "待命")
			var row := [u.name, str(u.lv), "%d / %d" % [u.hp, u.max_hp], "%d / %d" % [u.mp, u.max_mp] if u.max_mp > 0 else "—", st]
			var col: Color = Kit.SIDE_COLORS[side].lightened(0.4) if u.alive else Color("707070")
			for i in row.size():
				k.text(Vector2(x + cols[i], y), row[i], 16, col if i == 0 else (Color.WHITE if u.alive else Color("707070")))
			y += 30
	_close_hint(k, r)


static func draw_log(k, s) -> void:
	var r := Rect2(240, 90, 800, 540)
	_frame(k, r, "戰鬥紀錄")
	var lines: Array = s.battle.log_lines.slice(maxi(0, s.battle.log_lines.size() - 20))
	for i in lines.size():
		k.text(Vector2(r.position.x + 24, r.position.y + 68 + i * 22), lines[i], 14, Color("d8d8d8"))
	_close_hint(k, r)


static func draw_goal(k, s) -> void:
	var r := Rect2(340, 210, 600, 260)
	_frame(k, r, s.battle.stage["title"])
	k.wrapped(Vector2(r.position.x + 24, r.position.y + 76), s.battle.stage.get("goal", ""), r.size.x - 48, 17, Color("e8e0d0"))
	_close_hint(k, r)
