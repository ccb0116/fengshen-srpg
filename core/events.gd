extends RefCounted
## 關卡事件與勝敗判定。
## 觸發（trigger.type）：turn_start 某回合開始 / defeated 某單位被擊敗 / revealed 某單位現形 / enter 單位走到某格
## 動作（actions）：dialogue 對話 / log 紀錄 / reveal 現形 / spawn 增援 / set_side 改陣營 / set_ai 改行動方式 / win 直接勝利
## 勝利條件：defeat 擊敗某單位 / defeat_all 全滅敵軍 / reach 我軍走到某格
## 失敗條件：lost 某單位撤退（另外：我軍全滅、超過回合上限）


static func matches(b, trig: Dictionary, kind: String, data: Dictionary) -> bool:
	if trig["type"] != kind:
		return false
	match kind:
		"turn_start":
			return trig.get("turn", b.turn) == b.turn and trig.get("side", "player") == data["side"]
		"defeated", "revealed":
			return trig["id"] == data["unit"].id
		"enter":
			var u = data["unit"]
			if trig.has("side") and u.side != trig["side"]:
				return false
			return trig["tile"] == u.pos
	return false


static func fire(b, kind: String, data: Dictionary) -> void:
	var events: Array = b.stage.get("events", [])
	for i in events.size():
		var ev: Dictionary = events[i]
		if b.fired.has(i) and not ev.get("repeat", false):
			continue
		if matches(b, ev["trigger"], kind, data):
			b.fired[i] = true
			run_actions(b, ev["actions"])


static func run_actions(b, actions: Array) -> void:
	for act in actions:
		if act.has("dialogue"):
			b.pending_dialogue.append_array(act["dialogue"])
		if act.has("log"):
			b.add_log(act["log"])
		if act.has("reveal"):
			b.reveal(act["reveal"])
		if act.has("spawn"):
			for spec in act["spawn"]:
				b.spawn(spec)
		if act.has("set_side"):
			var u = b.get_unit(act["set_side"]["id"])
			if u != null:
				u.side = act["set_side"]["side"]
				u.acted = true
		if act.has("set_ai"):
			var u2 = b.get_unit(act["set_ai"]["id"])
			if u2 != null:
				u2.ai = act["set_ai"]["ai"]
		if act.has("win"):
			b.result = "win"
			b.result_reason = act["win"]


static func check_result(b) -> void:
	if b.result != "":
		return
	for c in b.stage.get("lose", []):
		if c["type"] == "lost":
			var u = b.get_unit(c["id"])
			if u != null and not u.alive:
				b.result = "lose"
				b.result_reason = "%s 撤退" % u.name
				return
	if b.living("player").is_empty():
		b.result = "lose"
		b.result_reason = "我軍全員撤退"
		return
	for c in b.stage.get("win", []):
		match c["type"]:
			"defeat":
				var t = b.get_unit(c["id"])
				if t != null and not t.alive:
					b.result = "win"
					b.result_reason = "擊敗 %s" % t.name
					return
			"defeat_all":
				if b.living("enemy").is_empty():
					b.result = "win"
					b.result_reason = "殲滅所有敵軍"
					return
			"reach":
				var o = b.unit_at(c["tile"])
				if o != null and o.side == "player":
					b.result = "win"
					b.result_reason = "%s 攻佔%s" % [o.name, b.terrain_at(c["tile"])["name"]]
					return
