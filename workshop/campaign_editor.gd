extends RefCounted
const Routes = preload("res://core/campaign.gd")
const Assignment = preload("res://core/assignment.gd")
const Book = preload("res://workshop/campaign_book.gd")
const Edition = preload("res://core/edition.gd")
const PanelView = preload("res://presentation/route_panel.gd")
var panel = PanelView.new()
var desk
var page = 0
var side = 0


func ensure():
	# A visit to this tab must preserve an unrelated map in the map editor.
	return Book.current(desk.doc)


func _picks():
	var doc = desk.doc
	var ids = doc.data.commanders.keys()
	var key = doc.current.commanders
	return [key, ids[(ids.find(key) + 1) % ids.size()]]


func draw(v):
	var doc = v.doc
	var t = Book.current(doc)
	if not t:
		v.txt(520, 256, "写下第一段航程", 32, v.CREAM, 1, 1)
		v.txt(520, 316, "从当前地图开始，或复制三个岛屿作为新战役。", 19, v.DIM, 0, 1)
		v.button(325, 399, 390, 65, "生成三关样板", "starter", starter, true)
		v.button(325, 488, 390, 65, "用当前地图新建", "create", _compose.bind(false))
		return
	if not doc.map_id in t.stages:
		v.txt(520, 151, doc.map.name, 28, v.CREAM, 1, 1, 608)
		panel.chart.fit(doc.map, Rect2(218, 200, 604, 290))
		panel.chart.ground(v, doc.data, doc.map, doc.map.owners, v.tick, false)
		panel.chart.army(v, doc.data, doc.map.units, v.tick, -1, true)
		v.txt(520, 542, "此图尚未加入「%s」" % t.name, 20, v.DIM, 0, 1, 601)
		v.button(252, 590, 253, 57, "加入当前战役", "add", _add.bind(doc.map_id), true)
		v.button(531, 590, 253, 57, "查看战役起点", "entry", visit.bind(t.entry))
		return
	panel.draw(v, doc.data, t, doc.map_id, _picks(), 188, visit)


func play():
	var doc = desk.doc
	var t = ensure()
	if not t:
		desk.feedback("请先新建一部战役")
		return
	if not doc.map_id in t.stages:
		desk.feedback("请先加入地图，或选中战役中的章节")
		return
	if not desk.validate_pack():
		return
	var run = Routes.start(doc.campaign_key, _picks(), 0, doc.map_id)
	desk.driver.begin_chapter(doc.data.duplicate(true), run, 0, 1, true)
	desk.driver.toast("本章试玩 · 进度不写入存档")


func _rebuild(top = false):
	if top:
		desk.nav.release()
		desk.nav.index = 0
	desk.refresh()
	desk.inspect.rebuild.call_deferred(top)


func _done(problem, text, reset = false):
	if problem:
		desk.feedback(problem)
		return
	if reset:
		page = 0
		side = 0
	panel.reset()
	_rebuild(reset)
	desk.feedback(text, false)


func _compose(copy):
	var problem = Book.compose(desk.doc, copy)
	_done(problem, "已复制航线，地图仍然共用" if copy else "已将当前地图设为起点", true)


func starter():
	var problem = Book.starter(desk.doc)
	_done(problem, "已创建三张独立地图、一种新兵种和一位自带技能的指挥官，可一次撤销", true)


func _erase():
	Book.erase(desk.doc)
	_done("", "已删除这部战役，所有地图与角色均保留", true)


func _choose(key):
	Book.select(desk.doc, key)
	_done("", "已选中战役 · " + Book.current(desk.doc).name, true)


func visit(key):
	desk.doc.select("maps", key)
	_rebuild()
	desk.feedback("已选中章节 · " + desk.doc.map.name, false)


func step():
	var t = ensure()
	if t:
		var chapters = Routes.ordered(t)
		visit(chapters[(chapters.find(desk.doc.map_id) + 1) % chapters.size()])


func _add(key):
	if key:
		Book.include_map(desk.doc, key)
		_done("", "已加入新章节，请在前一关设置通往这里的路线")


func _detach():
	_done(Book.detach(desk.doc), "已移除章节并清理相关路线，地图仍保留")


func _entry():
	desk.doc.set_field(ensure(), "entry", desk.doc.map_id)
	_done("", "已更新战役起点")


func _exit_changed(dest, key):
	Book.set_exit(desk.doc, key, dest)
	_done("", "已更新路线")


func _page(n):
	page = n
	_rebuild(true)


func _side(n):
	side = n
	_rebuild()


func _copy_hero():
	var field = Routes.LEADERS[side]
	var node = ensure().stages[desk.doc.map_id]
	var src = node.get(field, "")
	if not src:
		desk.doc.select("commanders", _picks()[side])
	_done(Book.copy_officer(desk.doc, side), "已为本章新建指挥官和独立技能，原角色保持不变")


func _jump(group):
	var doc = desk.doc
	var node = ensure().stages[doc.map_id]
	if group in ["commanders", "skills"]:
		var key = Routes.leaders(node, _picks())[side]
		doc.select("commanders", key)
		doc.select("skills", doc.data.commanders[key].skill)
	elif group == "units":
		for u in doc.map.units:
			if u.side == side:
				doc.select("units", u.type)
				break
	desk.change_tab(group)


func _allow(key):
	Book.allow(desk.doc, side, key)
	_rebuild()


func _names(group, keys):
	var labels = []
	for k in keys:
		labels.append(desk.doc.data[group][k].name)
	return labels


func _selector(i, label, items, picked, change, titles):
	var h = i._row()
	i._label(h, label, 94)
	i._list(h, items, picked, change, titles)


func form(i):
	desk = i.desk
	var doc = i.doc
	var t = ensure()
	var h = i._row()
	i._button(h, "三关样板", starter, true)
	i._button(h, "新建", _compose.bind(false))
	if not t:
		i._tip("样板会复制地图、兵种、指挥官与技能。保存后可从主菜单进入战役室。")
		return
	i._button(h, "复制", _compose.bind(true))
	var keys = doc.data.campaigns.keys()
	_selector(i, "战役", keys, doc.campaign_key, _choose, _names("campaigns", keys))
	var stages = Routes.ordered(t)
	if not doc.map_id in t.stages:
		i._button(i.form, "将当前地图加入战役", _add.bind(doc.map_id))
		i._button(i.form, "转到战役起点", visit.bind(t.entry))
		i._tip("也可以在上方点「新建」，用当前地图创建一部独立战役。")
		return
	_selector(i, "当前章节", stages, doc.map_id, visit, _names("maps", stages))
	h = i._row()
	for j in 4:
		i._button(h, ["路线", "阵容", "故事", "任务"][j], _page.bind(j), j == page)
	var node = t.stages[doc.map_id]
	match page:
		0:
			_routes(i, t, node, stages)
		1:
			_roster(i, node)
		2:
			_story(i, t, node)
		3:
			_mission(i, node)


func _routes(i, t, node, chapters):
	var missing = chapters.size() - Routes.reachable(t).size()
	if missing:
		i._tip("还有 %d 章从起点无法到达。可在下方添加连接。" % missing)
	var choices = [""]
	for key in i.doc.data.maps:
		if not key in chapters:
			choices.append(key)
	if choices.size() > 1:
		_selector(i, "加入地图", choices, "", _add, ["选择要添加的地图"] + _names("maps", choices.slice(1)))
	i._heading("从本章出发")
	for way in ["blue", "detour", "red", "draw"]:
		if way == "detour" and not node.get("blue", ""):
			continue
		var label = Edition.ui({"blue": "蓝方胜利", "detour": "蓝胜岔路", "red": "红方胜利", "draw": "平局"}[way])
		var ids = chapters.duplicate()
		if way == "detour":
			ids.erase(node.blue)
		var end = "不设岔路" if way == "detour" else "结束战役"
		_selector(
			i, label, [""] + ids, node.get(way, ""), _exit_changed.bind(way), [end] + _names("maps", ids)
		)
		if way == "detour" and node.get("detour", ""):
			var flags = Routes.flags(i.doc.map)
			i._select(node, "flag", [""] + flags.keys(), "岔路条件", ["开局选择"] + flags.values())
			if node.get("flag", "") and not node.flag in flags:
				i._button(i.form, "清除失效条件", _exit_changed.bind("", "flag"))
	if t.entry != i.doc.map_id:
		var h = i._row()
		i._button(h, "设为起点", _entry)
		i._button(h, "移出战役", desk._question.bind("移除本章及相连路线？地图仍会保留。", _detach))
	i._button(i.form, "编辑本章地图", _jump.bind("maps"))
	i._tip(Edition.ui("岔路只在蓝方胜利时生效。可让玩家开局选择，也可使用剧情选项。允许循环，指回本章即重试。"))


func _roster(i, node):
	var h = i._row()
	for n in 2:
		i._button(h, Edition.ui(["蓝方", "红方"][n]), _side.bind(n), side == n)
	var heroes = i.doc.data.commanders.keys()
	i._select(
		node, Routes.LEADERS[side], [""] + heroes, "本章指挥官", ["沿用出航设置"] + _names("commanders", heroes), true
	)
	i._button(i.form, "复制此人及技能，设为本章指挥官", _copy_hero)
	h = i._row()
	i._button(h, "改指挥官", _jump.bind("commanders"))
	i._button(h, "改技能", _jump.bind("skills"))
	i._button(h, "改首支部队的兵种", _jump.bind("units"))
	i._tip("直接修改会影响引用同一条目的其他章节。生产名单仅限制新生产的兵种，开局阵容在地图中调整。")
	var pool = node.get(Routes.POOLS[side], [])
	i._heading("允许生产  ·  " + ("%d 种" % pool.size() if pool else "全部"))
	i._button(i.form, "清空限制，允许全部兵种", _allow.bind(""))
	var units = i.doc.data.units
	for key in units:
		var label = (
			("✓  " if key in pool else "＋  ") + units[key].name + "   /   " + str(int(units[key].price))
		)
		i._button(i.form, label, _allow.bind(key), key in pool)


func _story(i, t, node):
	i._edit(t, "name", "战役名称")
	i._edit(t, "desc", "战役简介 · 最多 160 字", 160, true)
	i._edit(node, "brief", "本章开场简报 · 最多 240 字", 240, true)
	i._button(i.form, "编写对话、选项与地图事件", _jump.bind("events"))
	i._button(i.form, "删除这部战役", desk._question.bind("删除整部战役？所有地图、角色与技能仍然保留。", _erase))


func _mission(i, node):
	var active = node.get("mission", {})
	var key = active.get("kind", "")
	_selector(i, Edition.ui("蓝方任务"), Assignment.KINDS.keys(), key, _task, Assignment.KINDS.values())
	if not active:
		i._tip("沿用本图的胜利条件。可以增加限时任务，也可以通过剧情事件设定特殊结局。")
	else:
		var m = i.doc.map
		i._number(active, "days", [1, Assignment.days(i.doc.data, m)], "任务期限（天）")
		if key in Assignment.TARGETS:
			i._heading("点击左侧地图指定目标格")
			for axis in ["x", "y"]:
				var h = i._row()
				i._label(h, "列  /  从左到右" if axis == "x" else "行  /  从上到下", 145)
				i._qty(h, active[axis], 1, m.w if axis == "x" else m.h, _coordinate.bind(axis))
		i._tip(
			Edition.ui(
				{
					"reach": "蓝方任一队伍在目标格结束行动或被部署到目标格即胜利。仅经过不算抵达。",
					"secure": "蓝方必须占领金色标记的设施。选择中立或红方的设施作为目标。",
					"survive": "撑到期限当天的红方回合结束，蓝方获胜。",
					"limit": "期限当天红方行动结束时若蓝方尚未获胜，红方获胜。"
				}[key]
			)
		)
		i._tip(Edition.ui("地图和事件仍可提前决出胜负。除坚守外，逾期均判红方胜。"))
	i._button(i.form, "编辑本章地图", _jump.bind("maps"))
	i._button(i.form, "查看地图规则", _rules)


func _coordinate(value, axis):
	var doc = desk.doc
	var node = ensure().stages[doc.map_id]
	doc.set_field(node.mission, axis, value)
	var problem = Assignment.check(doc.data, doc.map, node.mission, node.get("blue_pool", []))
	desk.refresh()
	desk.feedback(problem if problem else Assignment.label(node.mission), not problem.is_empty())


func _rules():
	desk.inspect.local_rules = true
	desk.change_tab("rules")


func _task(kind):
	var doc = desk.doc
	var m = doc.map
	var node = ensure().stages[doc.map_id]
	var a = {}
	if kind:
		var cap = Assignment.days(doc.data, m)
		a = {"kind": kind, "days": clampi(node.get("mission", {}).get("days", mini(cap, 8)), 1, cap)}
		if kind in Assignment.TARGETS:
			var best = -1
			var distance = 9999
			var pool = node.get("blue_pool", [])
			var possible = Assignment.candidates(doc.data, m, pool)
			for p in m.tiles.size():
				a.x = p % int(m.w) + 1
				a.y = int(p / m.w) + 1
				if Assignment.check(doc.data, m, a, pool, possible):
					continue
				var delta = absf(a.x - (m.w + 1) * 0.5) + absf(a.y - (m.h + 1) * 0.5)
				if delta < distance:
					distance = delta
					best = p
			if best == -1:
				desk.feedback("此图没有合适的目标格，请先编辑地图")
				_rebuild()
				return
			a.x = best % int(m.w) + 1
			a.y = int(best / m.w) + 1
	doc.set_field(node, "mission", a)
	_done("", "已更新任务 · " + Assignment.KINDS[kind])


func point(where):
	var t = ensure()
	if page != 3 or not t or not desk.doc.map_id in t.stages:
		return
	var doc = desk.doc
	var a = t.stages[doc.map_id].get("mission", {}).duplicate()
	if not a.get("kind", "") in Assignment.TARGETS:
		return
	var p = panel.chart.find(where)
	if p < 0:
		return
	a.x = p % int(doc.map.w) + 1
	a.y = int(p / doc.map.w) + 1
	var error = Assignment.check(doc.data, doc.map, a, t.stages[doc.map_id].get("blue_pool", []))
	if error:
		desk.feedback(error)
		return
	doc.set_field(t.stages[doc.map_id], "mission", a)
	_rebuild()
	desk.feedback("已设置目标格 · " + Assignment.label(a), false)
