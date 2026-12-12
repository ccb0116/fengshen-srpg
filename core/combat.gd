extends RefCounted
## 普通攻擊：傷害、命中、爆擊、反擊、經驗。
## 公式集中在 phys_preview，調整平衡時改這裡即可。

const DB = preload("res://data/db.gd")


static func attack_targets(b, u, from: Vector2i) -> Array:
	var out: Array = []
	if not u.can_attack():
		return out
	for q in b.tiles_in_range(from, u.atk_range()):
		var t = b.unit_at(q)
		if t != null and b.is_hostile(u, t):
			out.append(t)
	return out


## 傷害 = (武力 × 1.5 − 防禦) × 受傷倍率；命中 = 85 + 速度差 × 3 − 地形迴避；爆擊 = 運 ÷ 2
static func phys_preview(b, a, d) -> Dictionary:
	var raw: float = b.effective_atk(a) * 1.5 - b.effective_def(d)
	var dmg := maxi(1, roundi(maxf(raw, 1.0) * b.damage_taken_mult(d)))
	var hit := clampi(85 + (a.spd - d.spd) * 3 - int(b.terrain_at(d.pos)["avoid"]), 20, 100)
	var crit := clampi(a.luk / 2, 0, 50)
	return {"dmg": dmg, "hit": hit, "crit": crit}


## 能反擊的條件：攻擊者在防守者的普通攻擊射程內（法術、法寶技不會走到這裡）
static func can_counter(b, defender, attacker) -> bool:
	if not defender.alive or not attacker.alive or not defender.can_attack():
		return false
	if not b.is_hostile(defender, attacker):
		return false
	var r: Array = defender.atk_range()
	var d: int = b.dist(defender.pos, attacker.pos)
	return d >= r[0] and d <= r[1]


static func strike(b, a, d) -> void:
	var pv := phys_preview(b, a, d)
	if b.rng.randi_range(1, 100) > pv["hit"]:
		b.fx.append({"type": "strike", "a": a, "d": d, "miss": true, "counter": b.counter_strike})
		b.add_log("%s 攻擊 %s，被閃開了" % [a.name, d.display_name()])
		return
	var dmg: int = pv["dmg"]
	var crit: bool = b.rng.randi_range(1, 100) <= pv["crit"]
	if crit:
		dmg = roundi(dmg * 1.5)
	var hp_from: int = d.hp
	d.hp = maxi(0, d.hp - dmg)
	b.fx.append({"type": "strike", "a": a, "d": d, "miss": false, "dmg": dmg, "crit": crit,
		"hp_from": hp_from, "hp_to": d.hp, "counter": b.counter_strike})
	b.add_log("%s 攻擊 %s，造成 %d 傷害%s" % [a.name, d.display_name(), dmg, "（爆擊！）" if crit else ""])
	grant_exp(b, a, d, d.hp == 0)
	if d.hp == 0:
		b.defeat(d)


static func do_attack(b, a, d) -> void:
	strike(b, a, d)
	if b.result == "" and can_counter(b, d, a):
		b.add_log("%s 反擊！" % d.name)
		b.counter_strike = true
		strike(b, d, a)
		b.counter_strike = false
	b.finish_action(a)


## 經驗：8 + 等級差 × 3；擊倒時加倍再加上對方的擊敗經驗
static func grant_exp(b, a, d, killed: bool) -> void:
	if a.side != "player":
		return
	var amt: int = 8 + (d.lv - a.lv) * 3
	if killed:
		amt = amt * 2 + int(d.exp_value)
	b.log_all(a.gain_exp(maxi(1, amt)))
