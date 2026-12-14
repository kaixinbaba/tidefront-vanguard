extends RefCounted
## A disposable two-actor trial. Resolve an actual order, never write a match or mutate a map.
const C = preload("res://core/catalog.gd")
const Battle = preload("res://core/battle.gd")
# These are role-based presets for the built-in islands. Custom rosters can omit any ID.
const CASES = [
	["bastion", "ranger", ["", ""], [100, 100], "clear", 0, ["lan", "bai"]],
	["whale", "skiff", ["water", "water"], [100, 100], "clear", 0, ["fin", "bai"]],
	["scout", "otter", ["wood", "city"], [82, 100], "rain", 1, ["sue", "mo"]],
	["kite", "manta", ["grass", "grass"], [100, 100], "wind", 0, ["lan", "bai"]],
	["lobber", "rover", ["grass", "road"], [91, 45], "clear", 0, ["oak", "mo"]],
	["ranger", "bastion", ["city", "wood"], [100, 94], "clear", 1, ["lan", "bai"]],
	["rover", "tender", ["road", "factory"], [86, 77], "clear", 0, ["mo", "oak"]],
	["prism", "kite", ["airport", "city"], [100, 100], "clear", 1, ["fin", "bai"]],
	["otter", "skiff", ["shoal", "water"], [95, 76], "rain", 0, ["sue", "fin"]],
	["manta", "whale", ["water", "port"], [77, 95], "wind", 1, ["lan", "mo"]],
	["mason", "scout", ["grass", "wood"], [100, 100], "clear", 0, ["fei", "yu"]],
	["ram", "bastion", ["bridge", "bridge"], [100, 100], "rain", 1, ["oak", "ka"]],
	["meteor", "ram", ["road", "factory"], [100, 100], "wind", 0, ["lin", "shi"]],
	["coach", "ranger", ["city", "wood"], [100, 100], "clear", 1, ["bo", "yin"]],
	["swift", "kite", ["water", "water"], [100, 100], "rain", 0, ["chao", "fin"]],
	["wasp", "eel", ["shoal", "water"], [100, 100], "wind", 1, ["mi", "sha"]],
	["lift", "mason", ["airport", "grass"], [100, 100], "clear", 0, ["lu", "jin"]],
	["halo", "coral", ["water", "water"], [100, 100], "rain", 1, ["mi", "lei"]],
	["eel", "whale", ["water", "water"], [100, 100], "wind", 0, ["sha", "lei"]],
	["ferryboat", "otter", ["port", "shoal"], [100, 100], "clear", 1, ["mo", "yu"]],
	["coral", "wasp", ["water", "water"], [100, 100], "rain", 0, ["lei", "chao"]],
	["dock", "ferryboat", ["port", "water"], [100, 100], "wind", 1, ["xi", "ye"]],
	["sol", "ram", ["road", "bridge"], [98, 100], "clear", 0, ["lan", "bai"]],
	["veil", "swift", ["grass", "airport"], [100, 98], "wind", 1, ["lin", "chao"]]
]
var target = ""
var tab = 0
var hp = [100, 100]
var officers = ["", ""]
var ground = ["", ""]
var distance = 0
var weather = "clear"
var first = 0


func ensure(doc):
	var units = doc.data.units
	if not units.has(target):
		target = units.keys()[mini(1, units.size() - 1)]
	for i in 2:
		if not doc.data.commanders.has(officers[i]):
			officers[i] = doc.data.commanders.keys()[i % doc.data.commanders.size()]
		if not doc.data.terrain.has(ground[i]):
			ground[i] = ""


func types(doc):
	return [doc.current.units, target]


func reverse(doc):
	var from = doc.current.units
	doc.select("units", target)
	target = from
	hp.reverse()
	officers.reverse()
	ground.reverse()


func tile(doc, i):
	if ground[i]:
		return ground[i]
	var u = doc.data.units[types(doc)[i]]
	var preferred = "water" if u.domain == "sea" else "road"
	var terrain = doc.data.terrain
	if terrain.has(preferred) and C.walk_cost(u, terrain[preferred]) > 0:
		return preferred
	for key in terrain:
		if C.walk_cost(u, terrain[key]) > 0:
			return key
	return ""


func resolve(doc) -> Dictionary:
	ensure(doc)
	var content = doc.data.duplicate()
	var units = types(doc)
	var source = content.units[units[0]]
	var spacing = distance if distance else int(source.min)
	var cells = []
	var owners = []
	var amount = C.Pairs.base(source, units[1], content.units[units[1]])
	if amount <= 0:
		return {"error": "该对位的基础伤害为 0，无法交锋"}
	if spacing < 1 or spacing > 16:
		return {"error": "距离应在 1 至 16 格之间"}
	var positions = [0, spacing]
	var starters = []
	for i in 2:
		var land = tile(doc, i)
		var row = content.units[units[i]]
		if not land or C.walk_cost(row, content.terrain[land]) == 0:
			return {"error": row.name + " 无法进入所选地形"}
		if i == 0:
			cells.resize(spacing + 1)
			owners.resize(spacing + 1)
			cells.fill(land)
			owners.fill(-1)
		cells[positions[i]] = land
		starters.append({"pos": positions[i], "side": (first + i) % 2, "type": units[i]})
	var mock = {
		"name": "工坊交锋",
		"w": spacing + 1,
		"h": 1,
		"events": [],
		"weather": weather,
		"tiles": cells,
		"units": starters,
		"owners": owners,
		"overrides": doc.map.overrides
	}
	content.erase("campaigns")
	content.maps = {"trial": mock}
	var game = Battle.new()
	var leaders = officers.duplicate()
	if first == 1:
		leaders.reverse()
	game.begin(content, "trial", leaders, 1)
	if first == 1:
		game.execute({"kind": "end"})
	for i in 2:
		game.unit(i + 1).hp = hp[i]
	var limit = game.reach(game.unit(1))
	if spacing < source.min or spacing > limit:
		return {"error": "距离 %d 不在先手射程 %d–%d 内" % [spacing, source.min, limit]}
	var report = []
	var predicted = game.forecast(game.unit(1), 0, game.unit(2), report)
	var no_reply = ""
	if predicted.hit >= hp[1]:
		no_reply = "目标兵力归零"
	elif game.rules.get("adjacent_reply", false) and spacing != 1:
		no_reply = "地图只允许相邻反击"
	elif game.base_damage(units[1], units[0]) == 0:
		no_reply = "反向对位禁止攻击"
	elif not game.can_hit(game.unit(2), spacing, game.unit(1), 0):
		no_reply = "先手方在反击射程外"
	elif not game.rules.counter:
		no_reply = "当前地图的反击倍率为零"
	elif not predicted.back:
		no_reply = "反击方的威力系数为零"
	if not game.execute({"kind": "strike", "id": 1, "dest": 0, "target": 2}):
		return {"error": "当前行动不合法，请检查条件"}
	if -game.last.delta != predicted.hit or game.last.back != predicted.back:
		return {"error": "预报与实际结算不一致"}
	return {
		"error": "",
		"battle": game,
		"event": game.last,
		"base": amount,
		"range": spacing,
		"report": report,
		"no_reply": no_reply
	}


func load_case(doc, index):
	if index < 0 or index >= CASES.size():
		return false
	var sample = CASES[index]
	if not doc.data.units.has(sample[0]) or not doc.data.units.has(sample[1]):
		return false
	doc.select("units", sample[0])
	target = sample[1]
	ground = sample[2].duplicate()
	hp = sample[3].duplicate()
	distance = 0
	weather = sample[4]
	first = sample[5]
	officers = sample[6].duplicate()
	ensure(doc)
	return true


func case_cursor(doc):
	for i in CASES.size():
		if CASES[i][0] == doc.current.units and CASES[i][1] == target:
			return i
	return -1
