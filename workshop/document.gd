extends RefCounted
## Pure document operations. The inspector works on the same pack schema as Battle.
const C = preload("res://core/catalog.gd")
var data = {}
var undo_stack = []
var redo_stack = []
var current = {}
var campaign_key = ""
var side = 0
var brush = "terrain"
var last_edit = ""
var revision = 0
var sequence = 0
var saved_revision = 0
var map_id: String:
	get:
		return current.maps
var map: Dictionary:
	get:
		return data.maps[current.maps]


func open(pack):
	data = pack
	campaign_key = first_campaign()
	for group in ["maps", "terrain", "units", "skills", "commanders"]:
		current[group] = data[group].keys()[0]
	undo_stack.clear()
	redo_stack.clear()
	saved()


func first_campaign() -> String:
	var keys = data.get("campaigns", {}).keys()
	return "" if keys.is_empty() else keys.front()


func saved():
	saved_revision = revision
	last_edit = ""


func dirty():
	return revision != saved_revision


func _snapshot():
	return [data.duplicate(true), current.duplicate(), revision, campaign_key]


func change(key = ""):
	# Coalesce repeated edits into one undo action while invalidating every live forecast.
	if not key or key != last_edit:
		undo_stack.append(_snapshot())
		if undo_stack.size() > 40:
			undo_stack.pop_front()
	last_edit = key
	sequence += 1
	revision = sequence
	redo_stack.clear()


func travel(redo = false) -> bool:
	var src = redo_stack if redo else undo_stack
	if src.is_empty():
		return false
	var dest = undo_stack if redo else redo_stack
	dest.append(_snapshot())
	var state = src.pop_back()
	data = state[0]
	current = state[1]
	revision = state[2]
	campaign_key = state[3]
	last_edit = ""
	return true


func set_field(row, key, value):
	if row.get(key) == value:
		return
	change(str(key))
	row[key] = value


func select(group, key):
	if data[group].has(key):
		current[group] = key
		last_edit = ""


func _next_key(group):
	var prefix = {
		"campaigns": "tour",
		"maps": "island", "units": "squad", "skills": "talent", "terrain": "land", "commanders": "officer"
	}[group]
	var n = 1
	while data.get(group, {}).has(prefix + "_" + str(n)):
		n += 1
	return prefix + "_" + str(n)


func _find(group, property, value):
	for key in data[group]:
		if data[group][key].get(property) == value:
			return key
	return data[group].keys()[0]


func create(group, duplicate = false):
	if data[group].size() >= 100:
		return "此分类最多 100 项"
	var key = _next_key(group)
	var row = data[group][current[group]].duplicate(true)
	change()
	if duplicate:
		row.name = row.name.left(19) + " · 副本"
	elif group == "maps":
		var ground = _find("terrain", "role", "")
		var hq = _find("terrain", "role", "hq")
		var base = _find("terrain", "produce", "land")
		var relay = _find("terrain", "role", "relay")
		var troop = data.units.keys()[0]
		for k in data.units:
			if data.units[k].capture > 0 and C.walk_cost(data.units[k], data.terrain[ground]) > 0:
				troop = k
				break
		var n = 13 * 9
		var t = []
		var o = []
		t.resize(n)
		t.fill(ground)
		o.resize(n)
		o.fill(-1)
		for p in [53, 63]:
			t[p] = hq
			o[p] = 0 if p == 53 else 1
		for p in [40, 76]:
			t[p] = base
			o[p] = 0 if p == 40 else 1
		t[58] = relay
		row = {
			"name": "新岛屿",
			"desc": "在工坊绘制的自定义地图。",
			"w": 13,
			"h": 9,
			"tiles": t,
			"owners": o,
			"units": [{"type": troop, "side": 0, "pos": 54}, {"type": troop, "side": 1, "pos": 62}],
			"weather": "clear",
			"overrides": {},
			"events": []
		}
	else:
		var defaults = C.stock()
		row = defaults[group][defaults[group].keys()[0]].duplicate(true)
		row.name = {"terrain": "新地形", "units": "新兵种", "skills": "新技能", "commanders": "新指挥官"}[group]
		if group == "commanders":
			row.skill = data.skills.keys()[0]
			row.erase("super_skill")
		elif group == "units":
			# Stock targets are not guaranteed to exist after loading a custom roster.
			row.erase("matchups")
	if duplicate and group == "units":
		copy_column(row, key, current.units)
	data[group][key] = row
	current[group] = key
	return ""


func copy_column(row, key, source):
	# Copy incoming values as well as the cloned row, including the old diagonal.
	for other in data.units.values() + [row]:
		if other.get("matchups", {}).has(source):
			other.matchups[key] = other.matchups[source]


func set_matchup(source: String, target: String, value = null) -> bool:
	if not data.units.has(source) or not data.units.has(target):
		return false
	if value != null and not C.Pairs.value_ok(value):
		return false
	var unit = data.units[source]
	var cells = unit.get("matchups", {})
	if cells.get(target) == value:
		return false
	change("@pair/" + source + "/" + target)
	if value == null:
		cells.erase(target)
	else:
		cells[target] = value
	if cells.is_empty():
		unit.erase("matchups")
	else:
		unit.matchups = cells
	return true


func remove(group) -> String:
	var key = current[group]
	if data[group].size() <= 1:
		return "此分类至少保留一项"
	var used = C.Campaign.dependency(data, group, key)
	if used:
		return used
	for m in data.maps.values():
		if group == "maps" and m != map and key in m.get("routes", {}).values():
			return "其他地图仍引用此后续关卡"
		if group == "terrain" and key in m.tiles:
			return "地形仍被地图「" + m.name + "」引用"
		if group == "units":
			for u in m.units:
				if u.type == key:
					return "兵种仍在地图「" + m.name + "」上"
			for e in m.events:
				if e.unit == key and e.kind == "spawn":
					return "增援仍在引用该兵种"
	if group == "skills":
		for officer in data.commanders.values():
			if officer.skill == key or officer.get("super_skill", "") == key:
				return "技能仍被「" + officer.name + "」使用"
	change()
	var before = data[group].keys().find(key)
	data[group].erase(key)
	current[group] = data[group].keys()[maxi(0, before - 1)]
	if group == "units":
		for row in data.units.values():
			if row.has("matchups"):
				row.matchups.erase(key)
				if row.matchups.is_empty():
					row.erase("matchups")
		for m in data.maps.values():
			for e in m.events:
				if e.unit == key:
					e.unit = current.units
	return ""


func resize(width: int, height: int) -> String:
	var m = map
	var old = int(m.w)
	if width == old and height == m.h:
		return ""
	if width < 5 or width > 32 or height < 5 or height > 24:
		return "尺寸必须为 5–32 × 5–24"
	for tour in data.get("campaigns", {}).values():
		var a = tour.stages.get(map_id, {}).get("mission", {})
		if a.get("kind", "") in C.Campaign.Assignment.TARGETS and (a.x > width or a.y > height):
			return "战役「%s」的目标格在新边界以外，请先移动目标" % tour.name
	for u in m.units:
		if int(u.pos) % old >= width or int(u.pos / old) >= height:
			return "边界外有单位，请先移动或移除"
	for e in m.events:
		if (
			(e.kind == "spawn" or e.trigger == "enter")
			and (int(e.pos) % old >= width or int(e.pos / old) >= height)
		):
			return "边界外有事件，请先调整坐标"
	change()
	var ground = _find("terrain", "role", "")
	var t = []
	var o = []
	for y in height:
		for x in width:
			var existing = x < old and y < m.h
			t.append(m.tiles[y * old + x] if existing else ground)
			o.append(m.owners[y * old + x] if existing else -1)
	for row in m.units + m.events:
		row.pos = clampi(int(row.pos / old) * width + int(row.pos) % old, 0, width * height - 1)
	m.w = width
	m.h = height
	m.tiles = t
	m.owners = o
	return ""


func sample(pos: int):
	for u in map.units:
		if u.pos == pos:
			brush = "unit"
			side = int(u.side)
			current.units = u.type
			return
	brush = "terrain"
	current.terrain = map.tiles[pos]
	side = int(map.owners[pos])


func paint(pos: int, first = true) -> String:
	# Start a new group, but only record its snapshot on the first actual change.
	if first:
		last_edit = ""
	if pos < 0 or pos >= map.tiles.size():
		return "位置超出地图"
	var m = map
	var old = {}
	for u in m.units:
		if u.pos == pos:
			old = u
			break
	match brush:
		"terrain":
			var tile = data.terrain[current.terrain]
			if old and C.walk_cost(data.units[old.type], tile) == 0:
				return "该地形与现有单位不兼容"
			var owner = side if tile.role != "" else -1
			if m.tiles[pos] == current.terrain and m.owners[pos] == owner:
				return ""
			change("@stroke")
			m.tiles[pos] = current.terrain
			m.owners[pos] = owner
		"owner":
			if data.terrain[m.tiles[pos]].role == "":
				return "请点击设施格设置归属"
			if m.owners[pos] == side:
				return ""
			change("@stroke")
			m.owners[pos] = side
		"unit":
			if side < 0:
				return "请先选择蓝方或红方"
			if C.walk_cost(data.units[current.units], data.terrain[m.tiles[pos]]) == 0:
				return "此兵种不能部署在这里"
			if old and old.type == current.units and old.side == side:
				return ""
			change("@stroke")
			if old:
				m.units.erase(old)
			m.units.append({"side": side, "type": current.units, "pos": pos})
		"erase":
			if old:
				change("@stroke")
				m.units.erase(old)
	return ""


func new_event():
	if map.events.size() >= 100:
		return "每张地图最多 100 条事件"
	change()
	map.events.append(
		{
			"trigger": "day",
			"side": 0,
			"day": 2,
			"kind": "talk",
			"value": 0,
			"pos": 0,
			"unit": current.units,
			"weather": "clear",
			"speaker": "群岛通信局",
			"text": "请在这里输入对话。",
			"threshold": 0,
			"needs": ""
		}
	)
	return ""


func branch_example() -> String:
	if map.events.size() > 97:
		return "示例需要 3 条事件空位"
	var used = []
	for ev in map.events:
		used.append(ev.get("flag_a", ""))
		used.append(ev.get("flag_b", ""))
	var n = 1
	while ("补给" + str(n)) in used or ("能量" + str(n)) in used:
		n += 1
	change()
	var choice = {
		"trigger": "start",
		"day": 1,
		"side": 0,
		"kind": "choice",
		"pos": 0,
		"unit": current.units,
		"value": 0,
		"threshold": 0,
		"weather": "clear",
		"needs": "",
		"speaker": "港口调度",
		"text": "本次靠港只能选一项支援，指挥官需要哪一种？",
		"answer_a": "补给金 +1200",
		"answer_b": "能量 +35",
		"flag_a": "补给" + str(n),
		"flag_b": "能量" + str(n)
	}
	map.events.append(choice)
	for i in 2:
		var event = {
			"trigger": "decision",
			"day": 1,
			"side": 0,
			"kind": "funds" if i == 0 else "charge",
			"pos": 0,
			"unit": current.units,
			"value": 1200 if i == 0 else 35,
			"weather": "clear",
			"needs": choice.flag_a if i == 0 else choice.flag_b,
			"speaker": "港口调度",
			"text": "已装载补给，祝航行顺利。" if i == 0 else "能量接入成功，指挥系统就绪。"
		}
		map.events.append(event)
	return ""
