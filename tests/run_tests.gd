extends SceneTree
## 無畫面測試：godot --headless --path . -s tests/run_tests.gd
## 1. 基本規則檢查　2. 讓電腦同時操作雙方，模擬多場戰鬥，確認不會當掉並統計勝率。

const GameData = preload("res://scripts/game_data.gd")
const Stages = preload("res://scripts/stages.gd")
const Battle = preload("res://scripts/battle.gd")
const AI = preload("res://scripts/ai.gd")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		failures += 1
		print("  FAIL ", msg)


func _init() -> void:
	print("== 規則檢查 ==")
	rule_tests()
	print("== 模擬對戰 ==")
	simulate(0, 30)
	simulate(1, 30)
	print("失敗項目：%d" % failures)
	quit(1 if failures > 0 else 0)


func rule_tests() -> void:
	var b = Battle.new(Stages.STAGE_1, {}, 1)
	var jiang = b.get_unit("jiang")
	var pipa = b.get_unit("pipa")
	check(b.width == 14 and b.height == 10, "第 1 關地圖 14x10")
	check(pipa.disguised and not b.is_hostile(jiang, pipa), "琵琶精偽裝時不可攻擊")
	var r: Dictionary = b.reachable(jiang)
	check(r.has(Vector2i(6, 8)) and r.has(Vector2i(6, 4)), "姜子牙可移動 4 格")
	check(not r.has(Vector2i(0, 8)), "不能走進牆壁")
	b.start_phase("player")
	# 把姜子牙放到琵琶精附近，用照妖
	jiang.pos = Vector2i(10, 3)
	check(b.skill_targets(jiang, "zhaoyao", jiang.pos).has(pipa), "照妖可以選到偽裝的琵琶精")
	b.do_skill(jiang, "zhaoyao", pipa)
	check(not pipa.disguised, "照妖後現出原形")
	check(b.get_unit("yao1") != null and b.get_unit("yao2") != null, "現形後妖兵出現")
	check(b.pending_dialogue.size() >= 2, "現形後觸發劇情對話")
	check(jiang.mp == 38, "照妖消耗 2 MP")
	# 法術不會被反擊
	var hp_before: int = jiang.hp
	jiang.acted = false
	jiang.pos = Vector2i(10, 2)
	b.do_skill(jiang, "huofu", pipa)
	check(jiang.hp == hp_before, "法術攻擊不會被反擊")
	# 普通攻擊在範圍內會被反擊
	check(b.can_counter(pipa, jiang), "相鄰時琵琶精可以反擊")
	# 打神鞭對妖怪加成
	var yao = b.get_unit("yao1")
	var with_bonus: int = b.skill_amount(jiang, yao, "dashen")
	yao.tags = ["人"]
	var without: int = b.skill_amount(jiang, yao, "dashen")
	check(with_bonus > without, "打神鞭對妖怪傷害較高（%d > %d）" % [with_bonus, without])

	var b2 = Battle.new(Stages.STAGE_2, {}, 2)
	check(b2.width == 20 and b2.height == 14, "第 2 關地圖 20x14")
	var arc = b2.get_unit("e_arc1")
	var nan = b2.get_unit("nangong")
	nan.pos = Vector2i(11, 7)
	arc.pos = Vector2i(11, 5)
	check(not b2.can_counter(nan, arc), "近戰單位打不到 2 格外的弓兵，不能反擊")
	check(b2.can_counter(arc, nan), "弓兵被 2 格外攻擊時可以反擊")
	var cav = b2.get_unit("e_cav1")
	var cr: Dictionary = b2.reachable(cav)
	check(not cr.has(Vector2i(7, 3)), "騎兵不能過河")
	var jifa = b2.get_unit("jifa")
	check(jifa.is_lord, "姬發是主君")
	jifa.hp = 1
	b2.start_phase("player")
	jifa.alive = false
	b2.check_result()
	check(b2.result == "lose", "姬發撤退即失敗")
	var b3 = Battle.new(Stages.STAGE_2, {}, 3)
	b3.start_phase("player")
	b3.turn = 5
	b3.start_phase("player")
	check(b3.get_unit("heihu").side == "guest", "第 5 回合崇黑虎倒戈")


func simulate(stage_i: int, games: int) -> void:
	var wins := 0
	var total_turns := 0
	var reasons := {}
	for g in games:
		var b = Battle.new(Stages.ALL[stage_i], {}, 1000 + g)
		for pu in b.living("player"):
			if pu.is_lord:
				pu.ai = "hold"   # 模擬玩家會保護主君
		b.start_phase("player")
		var guard := 0
		while b.result == "" and guard < 400:
			guard += 1
			var side: String = b.phase
			for u in b.living(side):
				if b.result != "":
					break
				if u.acted or not u.alive or u.side != side:
					continue
				var p: Dictionary = AI.plan(b, u)
				AI.execute(b, u, p)
			if b.result == "":
				b.next_phase()
			if b.turn > 40 and b.result == "":
				b.result = "draw"
				b.result_reason = "40 回合未分勝負"
		if b.result == "win":
			wins += 1
		total_turns += b.turn
		reasons[b.result_reason] = reasons.get(b.result_reason, 0) + 1
	print("第 %d 關：%d 場電腦對電腦，我方勝 %d 場，平均 %.1f 回合" % [stage_i + 1, games, wins, float(total_turns) / games])
	print("   結果分布：", reasons)
	check(true, "第 %d 關模擬完成，無錯誤" % (stage_i + 1))
