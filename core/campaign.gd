extends RefCounted
## A tour is a graph over maps in a content pack. A run only contains stable IDs.
## The map itself and its single-match routes are never altered by the campaign.
const Assignment = preload("res://core/assignment.gd")
const RESULTS = ["blue", "red", "draw"]
const EXITS = ["blue", "red", "draw", "detour"]
const LEADERS = ["player", "rival"]
const POOLS = ["blue_pool", "red_pool"]
const SLOTS = 3
const HISTORY = 64
# Map flags are capped at 24 characters. These two tokens cannot collide with user choices.
const MAIN = "/campaign/blue/primary/route/"
const FORK = "/campaign/blue/alternative/route/"


static func path(slot: int) -> String:
	assert(slot >= 0 and slot < SLOTS)
	return "user://campaign_%d.json" % (slot + 1)


static func flags(m: Dictionary) -> Dictionary:
	var items = {}
	for e in m.events:
		if e.kind == "choice":
			for k in ["a", "b"]:
				var id = e.get("flag_" + k, "")
				if id:
					items[id] = e.get("answer_" + k, id)
	return items


static func blank() -> Dictionary:
	return {
		"player": "", "rival": "", "brief": "",
		"blue": "", "red": "", "draw": "", "detour": "", "flag": "",
		"blue_pool": [], "red_pool": []
	}


static func _text(t, maximum, required = false):
	return t is String and t.length() <= maximum and (not required or not t.strip_edges().is_empty())


static func validate(pack: Dictionary) -> String:
	var tours = pack.get("campaigns", {})
	if not tours is Dictionary or tours.size() > 100:
		return "战役集合须为字典，最多 100 部"
	for id in tours:
		if not id is String or id.length() > 48 or not id.is_valid_ascii_identifier():
			return "战役标识无效"
		var tour = tours[id]
		if not tour is Dictionary or not _text(tour.get("name"), 24, true) or not _text(tour.get("desc", ""), 160):
			return "请检查战役名称和简介"
		if not tour.get("stages") is Dictionary or not tour.get("entry") is String or not tour.entry in tour.stages:
			return tour.name + " · 缺少起点"
		for key in tour.stages:
			if not key is String or not key in pack.maps or not tour.stages[key] is Dictionary:
				return tour.name + " · 章节地图不存在"
			var problem = _check_stage(pack, tour, key)
			if problem:
				return tour.name + " / " + pack.maps[key].name + " · " + problem
	return ""


static func _check_stage(pack, tour, key) -> String:
	var node = tour.stages[key]
	if not _text(node.get("brief", ""), 240):
		return "简报最多 240 字"
	for field in EXITS:
		var dest = node.get(field, "")
		if not dest is String or (dest and not dest in tour.stages):
			return "路线引用了战役之外的地图"
	var token = node.get("flag", "")
	var alt = node.get("detour", "")
	if not token is String or (token and (not alt or not token in flags(pack.maps[key]))):
		return "分支标记不存在，请重新选择"
	if alt and (not node.get("blue", "") or node.blue == alt):
		return "分支需要两张不同的蓝胜地图"
	for field in LEADERS:
		var officer = node.get(field, "")
		if not officer is String or (officer and not officer in pack.commanders):
			return "指定指挥官不存在"
	for field in POOLS:
		var pool = node.get(field, [])
		if not pool is Array or pool.size() > pack.units.size():
			return "生产名单无效"
		var seen = {}
		for unit in pool:
			if not unit is String or not unit in pack.units or unit in seen:
				return "生产名单有重复或不存在的兵种"
			seen[unit] = true
	return Assignment.check(pack, pack.maps[key], node.get("mission", {}), node.get("blue_pool", []))


## Non-recursive so that loops and user-created fallback routes are safe.
static func reachable(tour: Dictionary) -> Array:
	var found = []
	var queue = [tour.entry]
	while queue:
		var id = queue.pop_front()
		if id in found or not id in tour.stages:
			continue
		found.append(id)
		for way in EXITS:
			var dest = tour.stages[id].get(way, "")
			if dest and not dest in found:
				queue.append(dest)
	return found


static func ordered(tour: Dictionary) -> Array:
	var list = reachable(tour)
	for key in tour.stages:
		if key not in list:
			list.append(key)
	return list


static func leaders(stage: Dictionary, picks: Array) -> Array:
	var pair = picks.duplicate()
	for i in 2:
		var id = stage.get(LEADERS[i], "")
		if id:
			pair[i] = id
	return pair


static func start(id: String, picks: Array, slot: int, entry: String, local = false) -> Dictionary:
	return {"id": id, "picks": picks.duplicate(), "slot": slot, "trail": [entry], "step": 1, "local": local}


static func advance(run: Dictionary, dest: String) -> Dictionary:
	var r = run.duplicate(true)
	r.trail.append(dest)
	if r.trail.size() > HISTORY:
		r.trail.pop_front()
	r.step += 1
	return r


static func _int(n, low: int, high: int) -> bool:
	return (n is int or n is float) and n >= low and n <= high and int(n) == n


## Never accept a path or script from a save. Map and leader IDs must resolve in the snapshot.
static func decode(data, pack: Dictionary, arena: String, pair: Array) -> Dictionary:
	if not data is Dictionary or not data.get("id") is String or not data.id in pack.get("campaigns", {}):
		return {}
	if not _int(data.get("slot"), 0, SLOTS - 1) or not _int(data.get("step"), 1, 2147483647):
		return {}
	if not data.get("picks") is Array or data.picks.size() != 2:
		return {}
	for key in data.picks:
		if not key is String or not key in pack.commanders:
			return {}
	var tour = pack.campaigns[data.id]
	if not data.get("trail") is Array or data.trail.size() != mini(int(data.step), HISTORY):
		return {}
	if data.trail.back() != arena or (data.step <= HISTORY and data.trail.front() != tour.entry):
		return {}
	var prior = ""
	for key in data.trail:
		if not key is String or not key in tour.stages:
			return {}
		if prior:
			var linked = false
			for way in EXITS:
				if tour.stages[prior].get(way, "") == key:
					linked = true
			if not linked:
				return {}
		prior = key
	if pair != leaders(tour.stages[arena], data.picks):
		return {}
	var run = {"id": data.id, "picks": data.picks, "slot": int(data.slot), "step": int(data.step), "trail": data.trail}
	if data.has("local"):
		if not data.local is bool:
			return {}
		run.local = data.local
	return run


static func briefing(b):
	var tour = b.pack.campaigns[b.course.id]
	var node = tour.stages[b.s.arena]
	var message = node.get("brief", "")
	var first = "一方" if b.pack.get("edition") == "vanguard" else "蓝方"
	if b.mission:
		message += ("\n" if message else "") + first + "任务 · " + Assignment.label(b.mission)
	var note = {"side": 0, "speaker": tour.name, "text": message}
	if node.get("detour", "") and not node.get("flag", ""):
		note.text += ("\n" if message else "") + first + "获胜后，你要前往哪一站？"
		note.choices = [b.pack.maps[node.blue].name, b.pack.maps[node.detour].name]
		note.flags = [MAIN, FORK]
	if note.text:
		b.s.messages.append(note)


static func destination(stage: Dictionary, result: int, tokens: Array) -> String:
	if result < 0 or result >= RESULTS.size():
		return ""
	if result == 0 and stage.get("detour", ""):
		var token = stage.get("flag", "")
		if (token if token else FORK) in tokens:
			return stage.detour
	return stage.get(RESULTS[result], "")


static func dependency(pack: Dictionary, group: String, key: String) -> String:
	for tour in pack.get("campaigns", {}).values():
		if group == "maps" and key in tour.stages:
			return "请先从战役「%s」中移除该章节" % tour.name
		for node in tour.stages.values():
			for side in 2:
				if group == "commanders" and node.get(LEADERS[side], "") == key:
					return "战役「%s」仍指定了这位指挥官" % tour.name
				if group == "units" and key in node.get(POOLS[side], []):
					return "战役「%s」的生产名单仍在引用这个兵种" % tour.name
	return ""
