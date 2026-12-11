extends RefCounted
## 行動選單：列出可選的行動，以及選單的位置。

const DB = preload("res://data/db.gd")
const Kit = preload("res://ui/draw_kit.gd")

static func entries(s) -> Array:
	var u = s.selected
	var out: Array = []
	match s.menu_kind:
		"action":
			out.append({"id": "attack", "label": "攻擊", "enabled": not s.battle.attack_targets(u, u.pos).is_empty()})
			if not u.spells.is_empty():
				out.append({"id": "spell", "label": "法術", "enabled": true})
			if not u.treasures.is_empty():
				out.append({"id": "treasure", "label": "法寶技", "enabled": true})
			if not s.battle.items.is_empty():
				out.append({"id": "item", "label": "道具", "enabled": true})
			out.append({"id": "wait", "label": "待機", "enabled": true})
			out.append({"id": "back", "label": "取消", "enabled": true})
		"spell", "treasure":
			var lst: Array = u.spells if s.menu_kind == "spell" else u.treasures
			for sid in lst:
				var sk: Dictionary = DB.SKILLS[sid]
				var ok: bool = s.battle.skill_usable(u, sid) and not s.battle.skill_targets(u, sid, u.pos).is_empty()
				var cost := "MP %d" % sk["mp"]
				if sk["hp"] > 0:
					cost += " HP %d" % sk["hp"]
				out.append({"id": "skill:" + sid, "label": "%s（%s）" % [sk["name"], cost], "enabled": ok})
			out.append({"id": "back", "label": "返回", "enabled": true})
		"item":
			for iid in s.battle.items:
				var it: Dictionary = DB.ITEMS[iid]
				var ok2: bool = not s.battle.item_targets(u, iid).is_empty()
				out.append({"id": "item:" + iid, "label": "%s ×%d" % [it["name"], s.battle.items[iid]], "enabled": ok2})
			out.append({"id": "back", "label": "返回", "enabled": true})
	return out


static func origin(s, count: int) -> Vector2:
	var p: Vector2 = s.map_origin + Vector2(s.selected.pos) * Kit.TILE + Vector2(Kit.TILE + 6, 0)
	var w: float = Kit.MENU_W + 60
	if p.x + w > Kit.MAP_AREA.x:
		p.x = s.map_origin.x + s.selected.pos.x * Kit.TILE - w - 6
	p.y = clampf(p.y, 4, Kit.MAP_AREA.y - count * Kit.MENU_H - 4)
	return p
