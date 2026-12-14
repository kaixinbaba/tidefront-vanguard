extends RefCounted
## Content editing only. A starter is built off-document and committed as one undoable change.
const C = preload("res://core/catalog.gd")
const Routes = preload("res://core/campaign.gd")
const Doc = preload("res://workshop/document.gd")


static func current(doc) -> Dictionary:
	return doc.data.get("campaigns", {}).get(doc.campaign_key, {})


static func select(doc, id):
	doc.campaign_key = id
	var t = current(doc)
	if t:
		doc.select("maps", t.entry)


static func _insert(doc, tour):
	var id = doc._next_key("campaigns")
	if not doc.data.has("campaigns"):
		doc.data.campaigns = {}
	doc.data.campaigns[id] = tour
	select(doc, id)


static func compose(doc, copy = false) -> String:
	if doc.data.get("campaigns", {}).size() >= 100:
		return "战役数量已达上限"
	var t = current(doc)
	if copy and not t:
		return "没有可复制的战役"
	doc.change()
	if copy:
		var cloned = t.duplicate(true)
		cloned.name = t.name.left(18) + " · 副本"
		_insert(doc, cloned)
	else:
		var stages = {}
		stages[doc.map_id] = Routes.blank()
		_insert(doc, {"name": "新战役", "desc": "", "entry": doc.map_id, "stages": stages})
	return ""


static func _clone_captain(doc, key):
	var id = doc._next_key("commanders")
	var hero = doc.data.commanders[key].duplicate(true)
	hero.name = hero.name.left(14) + " · 新编"
	doc.data.commanders[id] = hero
	for k in ["skill", "super_skill"]:
		if hero.get(k, ""):
			var s = doc._next_key("skills")
			var sp = doc.data.skills[hero[k]].duplicate(true)
			sp.name = sp.name.left(14) + " · 新编"
			doc.data.skills[s] = sp
			hero[k] = s
	doc.select("commanders", id)
	doc.select("skills", hero.skill)
	return id


static func _room_for_officer(doc, key) -> String:
	if doc.data.commanders.size() >= 100:
		return "指挥官数量已达上限"
	var needed = 2 if doc.data.commanders[key].get("super_skill", "") else 1
	return "技能表空间不足" if doc.data.skills.size() + needed > 100 else ""


static func copy_officer(doc, side) -> String:
	var node = current(doc).stages[doc.map_id]
	var field = Routes.LEADERS[side]
	var base = node.get(field, "")
	if not base:
		base = doc.current.commanders
	var error = _room_for_officer(doc, base)
	if error:
		return error
	doc.change()
	node[field] = _clone_captain(doc, base)
	return ""


static func starter(doc) -> String:
	var problem = C.validate(doc.data)
	if problem:
		return "先修正当前草稿 · " + problem
	if doc.data.get("campaigns", {}).size() >= 100 or doc.data.maps.size() > 97:
		return "三关样板需要 3 个地图空位和 1 个战役空位"
	if doc.data.units.size() >= 100:
		return "兵种表空间不足"
	var base = doc.current.commanders
	problem = _room_for_officer(doc, base)
	if problem:
		return problem
	var draft = Doc.new()
	draft.open(doc.data.duplicate(true))
	var hero = _clone_captain(draft, base)
	var keys = doc.data.maps.keys()
	var first = keys.find(doc.map_id)
	var stages = {}
	var ids = []
	var unit_id = draft._next_key("units")
	for i in 3:
		var id = draft._next_key("maps")
		ids.append(id)
		var source = doc.data.maps[keys[(first + i) % keys.size()]]
		var m = source.duplicate(true)
		m.name = ["启航", "潮汐", "归港"][i] + " · " + source.name.left(17)
		m.erase("routes")
		draft.data.maps[id] = m
		var n = Routes.blank()
		n.player = hero
		n.rival = doc.data.commanders.keys()[(doc.data.commanders.keys().find(base) + i + 1) % doc.data.commanders.size()]
		n.brief = ["选一条航线。胜利后，分遣队将沿所选方向前进。", "守住航线，下一站就是港湾。", "抵达终点。这一关结束后，航程也将结束。"][i]
		stages[id] = n
		for u in m.units:
			if u.side != 0:
				continue
			if i == 0:
				var row = draft.data.units[u.type].duplicate(true)
				row.name = row.name.left(14) + " · 新编"
				draft.copy_column(row, unit_id, u.type)
				draft.data.units[unit_id] = row
			if C.walk_cost(draft.data.units[unit_id], draft.data.terrain[m.tiles[int(u.pos)]]) > 0:
				u.type = unit_id
				break
	stages[ids[0]].blue = ids[1]
	stages[ids[0]].detour = ids[2]
	stages[ids[1]].blue = ids[2]
	_insert(draft, {
		"name": "我的三岛航线",
		"desc": "三个独立副本，一位新指挥官和一个新兵种。可以从这里写下自己的故事。",
		"entry": ids.front(), "stages": stages
	})
	problem = C.validate(draft.data)
	if problem:
		return "未添加样板 · " + problem
	doc.change()
	doc.data = draft.data
	select(doc, draft.campaign_key)
	doc.select("commanders", hero)
	doc.select("skills", draft.current.skills)
	doc.select("units", unit_id)
	return ""


static func erase(doc):
	doc.change()
	doc.data.campaigns.erase(doc.campaign_key)
	select(doc, doc.first_campaign())


static func include_map(doc, key):
	var t = current(doc)
	if not t or not key in doc.data.maps:
		return
	if not key in t.stages:
		doc.change()
		t.stages[key] = Routes.blank()
	doc.select("maps", key)


static func detach(doc) -> String:
	var tour = current(doc)
	var key = doc.map_id
	if tour.stages.size() <= 1:
		return "至少保留一章，或删除整部战役"
	if tour.entry == key:
		return "先换一个战役起点"
	doc.change()
	tour.stages.erase(key)
	for node in tour.stages.values():
		for exit_key in Routes.EXITS:
			if node.get(exit_key) == key:
				node[exit_key] = ""
		if not node.get("blue", ""):
			node.blue = node.get("detour", "")
			node.detour = ""
		if not node.get("detour", ""):
			node.flag = ""
	doc.select("maps", tour.entry)
	return ""


static func set_exit(doc, key, dest):
	var node = current(doc).stages[doc.map_id]
	if node.get(key, "") == dest:
		return
	doc.change()
	node[key] = dest
	if key == "blue" and (not dest or dest == node.get("detour", "")):
		node.detour = ""
	if not node.get("detour", ""):
		node.flag = ""


static func allow(doc, side, key):
	var node = current(doc).stages[doc.map_id]
	var field = Routes.POOLS[side]
	doc.change()
	var list = node.get(field, []).duplicate()
	if not key:
		list.clear()
	elif key in list:
		list.erase(key)
	else:
		list.append(key)
	node[field] = list
