extends RefCounted
## 遊戲靜態資料：地形、兵種、技能、角色與敵兵範本。

const IMPASSABLE := 99

const TERRAIN := {
	".": {"name": "平地", "color": Color("8fbf6a"), "cost": {"foot": 1, "infantry": 1, "cavalry": 1, "fly": 1, "dig": 1}, "def": 0.0, "avoid": 0, "heal": 0.0},
	"_": {"name": "宮殿", "color": Color("cdb98f"), "cost": {"foot": 1, "infantry": 1, "cavalry": 1, "fly": 1, "dig": 1}, "def": 0.0, "avoid": 0, "heal": 0.0},
	"F": {"name": "森林", "color": Color("3f7d3a"), "cost": {"foot": 2, "infantry": 2, "cavalry": 3, "fly": 1, "dig": 1}, "def": 0.15, "avoid": 10, "heal": 0.0},
	"M": {"name": "山地", "color": Color("8a7a66"), "cost": {"foot": 3, "infantry": 1, "cavalry": 5, "fly": 1, "dig": 1}, "def": 0.25, "avoid": 15, "heal": 0.0},
	"W": {"name": "水域", "color": Color("4a7fc1"), "cost": {"foot": 99, "infantry": 99, "cavalry": 99, "fly": 1, "dig": 99}, "def": 0.0, "avoid": 0, "heal": 0.0},
	"#": {"name": "城牆", "color": Color("5b5552"), "cost": {"foot": 99, "infantry": 99, "cavalry": 99, "fly": 1, "dig": 2}, "def": 0.3, "avoid": 0, "heal": 0.0},
	"C": {"name": "城內", "color": Color("b8a07a"), "cost": {"foot": 1, "infantry": 1, "cavalry": 1, "fly": 1, "dig": 1}, "def": 0.05, "avoid": 0, "heal": 0.1},
	"G": {"name": "城門", "color": Color("9c6b3f"), "cost": {"foot": 1, "infantry": 1, "cavalry": 1, "fly": 1, "dig": 1}, "def": 0.2, "avoid": 10, "heal": 0.0},
	"T": {"name": "府邸", "color": Color("c46a5a"), "cost": {"foot": 1, "infantry": 1, "cavalry": 1, "fly": 1, "dig": 1}, "def": 0.2, "avoid": 10, "heal": 0.1},
}

## move_type 決定地形消耗；range = [最小, 最大] 普通攻擊距離
const CLASSES := {
	"軍師": {"move": 4, "move_type": "foot", "range": [1, 1]},
	"步將": {"move": 4, "move_type": "infantry", "range": [1, 1]},
	"騎將": {"move": 6, "move_type": "cavalry", "range": [1, 1]},
	"仙術": {"move": 4, "move_type": "foot", "range": [1, 1]},
	"弓兵": {"move": 4, "move_type": "foot", "range": [2, 3]},
	"妖": {"move": 4, "move_type": "foot", "range": [1, 1]},
	"平民": {"move": 0, "move_type": "foot", "range": [0, 0]},
}

## kind: spell（法術）或 treasure（法寶技）。兩者都不會被反擊。
## effect: damage / heal / reveal；target: enemy / ally / any
const SKILLS := {
	"huofu": {"name": "火符", "kind": "spell", "effect": "damage", "power": 8, "range": [1, 3], "mp": 5, "hp": 0, "target": "enemy", "desc": "以符火攻擊 1 名敵人"},
	"zhaoyao": {"name": "照妖", "kind": "spell", "effect": "reveal", "power": 0, "range": [1, 4], "mp": 2, "hp": 0, "target": "any", "desc": "照出偽裝成人的妖怪"},
	"huichun": {"name": "回春", "kind": "spell", "effect": "heal", "power": 12, "range": [1, 2], "mp": 4, "hp": 0, "target": "ally", "desc": "回復 1 名友軍的 HP"},
	"yaoyin": {"name": "妖音", "kind": "spell", "effect": "damage", "power": 4, "range": [1, 2], "mp": 4, "hp": 0, "target": "enemy", "desc": "以琵琶妖音傷敵"},
	"dashen": {"name": "打神鞭", "kind": "treasure", "effect": "damage", "power": 10, "range": [1, 2], "mp": 8, "hp": 0, "target": "enemy", "bonus_tags": ["仙", "妖"], "bonus": 1.5, "desc": "法寶技：對仙人、妖怪傷害 1.5 倍"},
}

const PASSIVES := {
	"xinghuang": {"name": "杏黃旗", "desc": "相鄰友軍受到的傷害 -20%"},
	"rende": {"name": "仁德", "desc": "周圍 2 格內友軍武力 +2"},
	"jianshou": {"name": "堅守", "desc": "本回合未移動時防禦 +4"},
}

const ITEMS := {
	"danyao": {"name": "丹藥", "heal": 20, "range": [0, 1], "desc": "回復自己或相鄰友軍 20 HP"},
}

## growth：每升 1 級增加的能力
const CHARACTERS := {
	"jiang": {"name": "姜子牙", "short": "姜", "cls": "軍師", "hp": 34, "mp": 40, "atk": 6, "mag": 12, "def": 5, "spd": 5, "luk": 8,
		"growth": {"hp": 3, "mp": 3, "atk": 1, "mag": 2, "def": 1, "spd": 1, "luk": 1},
		"spells": ["huofu", "zhaoyao"], "treasures": ["dashen"], "passives": ["xinghuang"], "tags": ["人"]},
	"jifa": {"name": "姬發", "short": "發", "cls": "步將", "hp": 32, "mp": 0, "atk": 8, "mag": 3, "def": 6, "spd": 5, "luk": 6, "lord": true,
		"growth": {"hp": 3, "mp": 0, "atk": 1, "mag": 1, "def": 1, "spd": 1, "luk": 1},
		"spells": [], "treasures": [], "passives": ["rende"], "tags": ["人"]},
	"nangong": {"name": "南宮适", "short": "适", "cls": "步將", "hp": 38, "mp": 0, "atk": 11, "mag": 1, "def": 8, "spd": 3, "luk": 3,
		"growth": {"hp": 4, "mp": 0, "atk": 2, "mag": 0, "def": 2, "spd": 0, "luk": 1},
		"spells": [], "treasures": [], "passives": ["jianshou"], "tags": ["人"]},
	"sanyi": {"name": "散宜生", "short": "散", "cls": "仙術", "hp": 24, "mp": 30, "atk": 3, "mag": 9, "def": 3, "spd": 5, "luk": 5,
		"growth": {"hp": 2, "mp": 3, "atk": 0, "mag": 2, "def": 1, "spd": 1, "luk": 1},
		"spells": ["huichun"], "treasures": [], "passives": [], "tags": ["人"]},
	"wuji": {"name": "武吉", "short": "吉", "cls": "步將", "hp": 30, "mp": 0, "atk": 8, "mag": 2, "def": 5, "spd": 6, "luk": 5,
		"growth": {"hp": 3, "mp": 0, "atk": 2, "mag": 0, "def": 1, "spd": 2, "luk": 1},
		"spells": [], "treasures": [], "passives": [], "tags": ["人"]},
}

const TEMPLATES := {
	"gongnv": {"name": "宮女", "short": "女", "cls": "平民", "hp": 10, "mp": 0, "atk": 0, "mag": 0, "def": 0, "spd": 0, "luk": 0, "tags": ["人"]},
	"pipa": {"name": "琵琶精", "short": "琶", "cls": "妖", "hp": 42, "mp": 24, "atk": 7, "mag": 6, "def": 4, "spd": 6, "luk": 4,
		"spells": ["yaoyin"], "tags": ["妖"], "exp": 40},
	"yaobing": {"name": "妖兵", "short": "妖", "cls": "妖", "hp": 16, "mp": 0, "atk": 5, "mag": 1, "def": 2, "spd": 4, "luk": 2, "tags": ["妖"], "exp": 15},
	"chong_inf": {"name": "崇城步兵", "short": "步", "cls": "步將", "hp": 24, "mp": 0, "atk": 8, "mag": 1, "def": 5, "spd": 4, "luk": 2, "tags": ["人"], "exp": 15},
	"chong_cav": {"name": "崇城騎兵", "short": "騎", "cls": "騎將", "hp": 26, "mp": 0, "atk": 9, "mag": 1, "def": 5, "spd": 6, "luk": 3, "tags": ["人"], "exp": 18},
	"chong_arc": {"name": "崇城弓兵", "short": "弓", "cls": "弓兵", "hp": 18, "mp": 0, "atk": 7, "mag": 1, "def": 3, "spd": 5, "luk": 3, "tags": ["人"], "exp": 15},
	"chong_houhu": {"name": "崇侯虎", "short": "侯", "cls": "騎將", "hp": 50, "mp": 0, "atk": 12, "mag": 2, "def": 8, "spd": 6, "luk": 5, "tags": ["人"], "exp": 50},
	"chong_heihu": {"name": "崇黑虎", "short": "黑", "cls": "騎將", "hp": 45, "mp": 0, "atk": 12, "mag": 4, "def": 8, "spd": 6, "luk": 6, "tags": ["人"], "exp": 0},
}

const SIDE_COLORS := {
	"player": Color("3d6fd8"),
	"guest": Color("2f9e5b"),
	"enemy": Color("c8423b"),
	"npc": Color("9a9a9a"),
	"neutral": Color("d0a52c"),
}

const SIDE_NAMES := {"player": "我軍", "guest": "友軍", "enemy": "敵軍", "npc": "平民", "neutral": "中立"}
