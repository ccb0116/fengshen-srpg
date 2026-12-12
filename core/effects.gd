extends RefCounted
## 法術、法寶技與道具的效果。兩種技能都不會被反擊。
## 效果種類（skills.csv 的「效果」欄）：damage 傷害 / heal 回復 / reveal 照出偽裝。

const DB = preload("res://data/db.gd")
const Combat = preload("res://core/combat.gd")
const Events = preload("res://core/events.gd")


static func skill_usable(b, u, sid: String) -> bool:
	var s: Dictionary = DB.SKILLS[sid]
	return u.mp >= s["mp"] and u.hp > s["hp"]


static func skill_targets(b, u, sid: String, from: Vector2i) -> Array:
	var s: Dictionary = DB.SKILLS[sid]
	var out: Array = []
	for q in b.tiles_in_range(from, s["range"]):
		var t = b.unit_at(q)
		if t == null:
			continue
		match s["target"]:
			"enemy":
				if b.is_hostile(u, t):
					out.append(t)
			"ally":
				if b.is_friendly(u, t) and t.hp < t.max_hp:
					out.append(t)
			"any":
				if t != u:
					out.append(t)
	return out


static func item_targets(b, u, iid: String) -> Array:
	var it: Dictionary = DB.ITEMS[iid]
	var out: Array = []
	for q in b.tiles_in_range(u.pos, it["range"]):
		var t = b.unit_at(q)
		if t != null and b.is_friendly(u, t) and t.hp < t.max_hp:
			out.append(t)
	return out


## 法術傷害 = 威力 + 法 − 對方法 ÷ 2；法寶技傷害 = 威力 + 武 + 法 ÷ 2 − 對方防 ÷ 2；回復 = 威力 + 法
static func skill_amount(b, a, d, sid: String) -> int:
	var s: Dictionary = DB.SKILLS[sid]
	match s["effect"]:
		"damage":
			var raw: float
			if s["kind"] == "treasure":
				raw = s["power"] + b.effective_atk(a) + a.mag * 0.5 - b.effective_def(d) * 0.5
			else:
				raw = s["power"] + a.mag - d.mag * 0.5
			for tg in s.get("bonus_tags", []):
				if d.tags.has(tg):
					raw *= s.get("bonus", 1.0)
					break
			return maxi(1, roundi(maxf(raw, 1.0) * b.damage_taken_mult(d)))
		"heal":
			return s["power"] + a.mag
	return 0


static func do_skill(b, a, sid: String, t) -> void:
	var s: Dictionary = DB.SKILLS[sid]
	a.mp -= s["mp"]
	a.hp = maxi(1, a.hp - s["hp"])
	match s["effect"]:
		"damage":
			var dmg := skill_amount(b, a, t, sid)
			b.fx.append({"type": "skill", "a": a, "t": t, "name": s["name"], "effect": "damage",
				"amount": dmg, "hp_from": t.hp, "hp_to": maxi(0, t.hp - dmg)})
			t.hp = maxi(0, t.hp - dmg)
			b.add_log("%s 使用%s，對 %s 造成 %d 傷害" % [a.name, s["name"], t.display_name(), dmg])
			Combat.grant_exp(b, a, t, t.hp == 0)
			if t.hp == 0:
				b.defeat(t)
		"heal":
			var amt := mini(skill_amount(b, a, t, sid), t.max_hp - t.hp)
			b.fx.append({"type": "skill", "a": a, "t": t, "name": s["name"], "effect": "heal",
				"amount": amt, "hp_from": t.hp, "hp_to": t.hp + amt})
			t.hp += amt
			b.add_log("%s 使用%s，%s 回復 %d HP" % [a.name, s["name"], t.name, amt])
			b.log_all(a.gain_exp(10))
		"reveal":
			b.fx.append({"type": "skill", "a": a, "t": t, "name": s["name"], "effect": "reveal", "amount": 0})
			if t.disguised:
				t.disguised = false
				b.add_log("%s 使用%s——%s 現出原形！" % [a.name, s["name"], t.name])
				b.log_all(a.gain_exp(15))
				Events.fire(b, "revealed", {"unit": t})
			else:
				b.add_log("%s 使用%s：這位%s只是普通人" % [a.name, s["name"], t.display_name()])
	b.finish_action(a)


static func use_item(b, a, iid: String, t) -> void:
	var it: Dictionary = DB.ITEMS[iid]
	b.items[iid] = b.items.get(iid, 0) - 1
	if b.items[iid] <= 0:
		b.items.erase(iid)
	var amt := mini(int(it["heal"]), t.max_hp - t.hp)
	b.fx.append({"type": "skill", "a": a, "t": t, "name": it["name"], "effect": "heal",
		"amount": amt, "hp_from": t.hp, "hp_to": t.hp + amt})
	t.hp += amt
	b.add_log("%s 使用%s，%s 回復 %d HP" % [a.name, it["name"], t.name, amt])
	b.finish_action(a)
