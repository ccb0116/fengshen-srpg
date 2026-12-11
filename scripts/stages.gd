extends RefCounted
## 關卡資料。地圖每個字元代表一格，對照 game_data.gd 的 TERRAIN。

const STAGE_1 := {
	"id": "s1",
	"title": "第 1 關　朝歌除妖",
	"goal": "勝利：擊敗琵琶精　失敗：姜子牙撤退",
	"map": [
		"##############",
		"#____________#",
		"#_#__#__#__#_#",
		"#____________#",
		"#__WW____WW__#",
		"#__WW____WW__#",
		"#____________#",
		"#_#__#__#__#_#",
		"#____________#",
		"######__######",
	],
	"party": [{"id": "jiang", "pos": Vector2i(6, 8)}],
	"items": {"danyao": 2},
	"units": [
		{"tpl": "gongnv", "id": "npc1", "side": "npc", "ai": "idle", "pos": Vector2i(3, 1)},
		{"tpl": "gongnv", "id": "npc2", "side": "npc", "ai": "idle", "pos": Vector2i(7, 3)},
		{"tpl": "gongnv", "id": "npc3", "side": "npc", "ai": "idle", "pos": Vector2i(12, 6)},
		{"tpl": "pipa", "id": "pipa", "side": "enemy", "ai": "aggressive", "lv": 2, "pos": Vector2i(10, 1), "disguised": true},
	],
	"win": [{"type": "defeat", "id": "pipa"}],
	"lose": [{"type": "lost", "id": "jiang"}],
	"turn_limit": 0,
	"intro": [
		["旁白", "商朝末年，紂王無道。宮中來了一位美貌宮女，夜夜彈奏琵琶，宮人接連失蹤。"],
		["姜子牙", "貧道奉師命下山，今日入宮，正是要看看這妖氣從何而來。"],
		["姜子牙", "四位宮女之中，必有一位是妖怪所化。先用「法術 → 照妖」把她照出原形！"],
		["提示", "點選姜子牙 → 點藍色格子移動 → 在選單中選擇行動。照妖消耗 2 MP，照到普通宮女不會有事。"],
	],
	"events": [
		{"trigger": {"type": "revealed", "id": "pipa"}, "actions": [
			{"dialogue": [
				["琵琶精", "哼，好個多管閒事的老道！姊妹們，出來把他撕了！"],
				["姜子牙", "果然是妳。打神鞭對妖怪特別有效，再配合火符，一舉拿下！"],
			]},
			{"spawn": [
				{"tpl": "yaobing", "id": "yao1", "side": "enemy", "pos": Vector2i(9, 2)},
				{"tpl": "yaobing", "id": "yao2", "side": "enemy", "pos": Vector2i(11, 3)},
			]},
		]},
		{"trigger": {"type": "turn_start", "turn": 4, "side": "player"}, "actions": [
			{"reveal": "pipa"},
		]},
		{"trigger": {"type": "defeated", "id": "pipa"}, "actions": [
			{"dialogue": [
				["琵琶精", "啊……我的琵琶……"],
				["姜子牙", "妖物已除。只是這朝歌的妖氣，恐怕不只她一個。"],
			]},
		]},
	],
	"outro": [
		["旁白", "姜子牙以三昧真火燒出琵琶精原形，卻因此得罪了紂王身邊的妲己。"],
		["旁白", "他離開朝歌，來到渭水之濱垂釣，等待真正的明主。"],
		["旁白", "西伯侯姬昌親訪渭水，拜姜子牙為丞相。數年後，崇侯虎在紂王面前讒害西岐，西岐決定出兵伐崇。"],
	],
}

const STAGE_2 := {
	"id": "s2",
	"title": "第 2 關　伐崇城",
	"goal": "勝利：擊敗崇侯虎，或我軍佔領府邸（紅色格）　失敗：姬發撤退、或超過 20 回合",
	"map": [
		"MMF....W...MMMMMMMMM",
		"MF.....W..FF......MM",
		"F.........#########M",
		"..FF...W..#CCCCCCC#M",
		"..F....W..#C#CCC#C#M",
		".......W.F#CCCCCCC#M",
		"..........GCCCCCTC#M",
		"..........GCCCCCCC#M",
		".......W.F#CCCCCCC#M",
		"..F....W..#C#CCC#C#M",
		"..FF...W..#CCCCCCC#M",
		"F.........#########M",
		"MF.....W..FF....MMMM",
		"MMF....W...MMMMMMMMM",
	],
	"party": [
		{"id": "jiang", "pos": Vector2i(2, 6)},
		{"id": "jifa", "pos": Vector2i(1, 7)},
		{"id": "nangong", "pos": Vector2i(3, 7)},
		{"id": "sanyi", "pos": Vector2i(1, 5)},
		{"id": "wuji", "pos": Vector2i(3, 5)},
	],
	"items": {"danyao": 3},
	"units": [
		{"tpl": "chong_inf", "id": "e_inf1", "side": "enemy", "lv": 2, "pos": Vector2i(8, 6)},
		{"tpl": "chong_inf", "id": "e_inf2", "side": "enemy", "lv": 2, "pos": Vector2i(8, 7)},
		{"tpl": "chong_cav", "id": "e_cav1", "side": "enemy", "lv": 2, "pos": Vector2i(9, 3)},
		{"tpl": "chong_cav", "id": "e_cav2", "side": "enemy", "lv": 2, "pos": Vector2i(9, 10)},
		{"tpl": "chong_arc", "id": "e_arc1", "side": "enemy", "lv": 2, "ai": "hold", "pos": Vector2i(11, 5)},
		{"tpl": "chong_arc", "id": "e_arc2", "side": "enemy", "lv": 2, "ai": "hold", "pos": Vector2i(11, 8)},
		{"tpl": "chong_inf", "id": "e_inf3", "side": "enemy", "lv": 2, "ai": "hold", "pos": Vector2i(13, 6)},
		{"tpl": "chong_inf", "id": "e_inf4", "side": "enemy", "lv": 2, "ai": "hold", "pos": Vector2i(13, 7)},
		{"tpl": "chong_houhu", "id": "houhu", "side": "enemy", "lv": 4, "ai": "hold", "pos": Vector2i(16, 6)},
		{"tpl": "chong_heihu", "id": "heihu", "side": "neutral", "lv": 4, "ai": "idle", "pos": Vector2i(17, 10)},
	],
	"win": [{"type": "defeat", "id": "houhu"}, {"type": "reach", "tile": Vector2i(16, 6)}],
	"lose": [{"type": "lost", "id": "jifa"}],
	"turn_limit": 20,
	"intro": [
		["旁白", "崇侯虎在紂王面前屢進讒言，害得西伯侯姬昌被囚七年。如今西岐兵臨崇城。"],
		["姬發", "丞相，崇城城高牆厚，我們該如何進攻？"],
		["姜子牙", "城門是唯一的入口。先在河邊擊退出城的兵馬，再集中攻門。"],
		["姜子牙", "南宮將軍不移動時防禦更堅，適合守在橋頭；散大夫可用回春為大家療傷。"],
		["提示", "姬發撤退即失敗，請讓他待在後方，並善用他的「仁德」光環（周圍 2 格友軍武力 +2）。"],
		["崇黑虎", "（城中）兄長倒行逆施……我崇黑虎，該站在哪一邊？"],
	],
	"events": [
		{"trigger": {"type": "turn_start", "turn": 5, "side": "player"}, "actions": [
			{"dialogue": [
				["崇黑虎", "兄長！你害盡忠良，崇家的名聲都被你毀了。今日我崇黑虎助西岐一臂之力！"],
				["崇侯虎", "黑虎，你竟敢背叛我？！"],
				["姜子牙", "崇黑虎將軍倒戈了！他會自行行動，協助我軍。"],
			]},
			{"set_side": {"id": "heihu", "side": "guest"}},
			{"set_ai": {"id": "heihu", "ai": "aggressive"}},
			{"set_ai": {"id": "houhu", "ai": "aggressive"}},
		]},
		{"trigger": {"type": "defeated", "id": "e_inf1"}, "actions": [
			{"dialogue": [["崇侯虎", "沒用的東西！弓兵守住城門，誰都不准放進來！"]]},
		]},
		{"trigger": {"type": "enter", "side": "player", "tile": Vector2i(10, 6)}, "actions": [
			{"dialogue": [["姜子牙", "城門已破！直取府邸！"]]},
			{"set_ai": {"id": "e_inf3", "ai": "aggressive"}},
			{"set_ai": {"id": "e_inf4", "ai": "aggressive"}},
		]},
		{"trigger": {"type": "enter", "side": "player", "tile": Vector2i(10, 7)}, "actions": [
			{"dialogue": [["姜子牙", "城門已破！直取府邸！"]]},
			{"set_ai": {"id": "e_inf3", "ai": "aggressive"}},
			{"set_ai": {"id": "e_inf4", "ai": "aggressive"}},
		]},
		{"trigger": {"type": "defeated", "id": "houhu"}, "actions": [
			{"dialogue": [["崇侯虎", "我不甘心……紂王不會放過你們的……"]]},
		]},
	],
	"outro": [
		["姬發", "崇城已破，父王的冤屈總算得報。"],
		["姜子牙", "這只是開始。紂王身邊奸佞仍在，天下百姓還在受苦。"],
		["旁白", "不久，鎮國武成王黃飛虎因家人受辱，反出朝歌，一路殺向五關……"],
		["旁白", "（原型到此結束。第 3 關「反出五關」製作中。）"],
	],
}

const ALL := [STAGE_1, STAGE_2]
