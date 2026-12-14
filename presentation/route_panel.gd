extends RefCounted
## Lobby and editor share the same stage preview. All links navigate without mutating the graph.
const Routes = preload("res://core/campaign.gd")
const Chart = preload("res://presentation/chart.gd")
const Ink = preload("res://presentation/ink.gd")
var chart = Chart.new()


func reset():
	chart.tiles.cache.clear()


func draw(v, pack, tour, key, picks, x, visit):
	var links = Routes.ordered(tour)
	var number = links.find(key)
	var m = pack.maps[key]
	var node = tour.stages[key]
	var commanders = Routes.leaders(node, picks)
	Ink.uniforms(pack.commanders[commanders[0]], pack.commanders[commanders[1]])
	var entry = key == tour.entry
	var connected = key in Routes.reachable(tour)
	v.txt(x + 23, 148, tour.name, 28, Ink.CREAM, 1, 0, 371)
	v.button(
		x + 410,
		125,
		45,
		43,
		"‹",
		"last",
		visit.bind(links[posmod(number - 1, links.size())]),
		false,
		Ink.AQUA,
		27,
		links.size() > 1
	)
	v.txt(x + 524, 147, "预览  %02d / %02d" % [number + 1, links.size()], 17, Ink.DIM, 1, 1)
	v.button(
		x + 593,
		125,
		45,
		43,
		"›",
		"next",
		visit.bind(links[(number + 1) % links.size()]),
		false,
		Ink.AQUA,
		27,
		links.size() > 1
	)
	v.lines(x + 23, 192, tour.get("desc", ""), 613, 17, Ink.DIM, 23, 2)
	v.card(x + 21, 240, 334, 223, Ink.INK, Ink.EDGE, false)
	chart.fit(m, Rect2(x + 31, 250, 314, 203))
	chart.ground(v, pack, m, m.owners, v.tick, false)
	chart.army(v, pack, m.units, v.tick, -1, true)
	var mission = node.get("mission", {})
	var beacon = Routes.Assignment.target(mission, m)
	if beacon >= 0:
		chart.marker(v, beacon, v.tick)
	v.txt(x + 376, 258, m.name, 22, Ink.WHITE, 1, 0, 164)
	if entry:
		v.tag(x + 549, 245, "起点", Ink.GOLD, 84)
	elif not connected:
		v.tag(x + 549, 245, "未连接", Ink.RED, 84)
	else:
		v.button(x + 543, 239, 94, 35, "回到起点", "entry", visit.bind(tour.entry), false, Ink.AQUA, 15)
	var leaders = Routes.leaders(node, picks)
	for side in 2:
		var hero = pack.commanders[leaders[side]]
		var y = 290 + side * 89
		v.face(x + 378, y, 67, hero, Ink.TEAMS[side])
		v.txt(x + 461, y + 12, hero.name, 20, Ink.TEAMS[side], 1, 0, 176)
		var lineup = node.get(Routes.POOLS[side], [])
		var note = "可生产 %d 种" % lineup.size() if lineup else "全部兵种"
		if not m.overrides.get("recruit", pack.rules.recruit):
			note = "固定阵容"
		var locked = "指定" if node.get(Routes.LEADERS[side], "") else "自选"
		v.txt(x + 461, y + 40, locked + "  /  " + note, 15, Ink.DIM, 0, 0, 174)
		v.txt(x + 461, y + 61, pack.skills[hero.skill].name, 15, Ink.CREAM, 1, 0, 174)
	var brief = node.get("brief", "")
	v.lines(x + 25, 489, brief if brief else m.desc, 613, 17, Ink.WHITE, 24, 1 if mission else 2)
	if mission:
		v.txt(x + 25, 515, Ink.FACTIONS[0] + "任务 · " + Routes.Assignment.label(mission), 17, Ink.GOLD, 1)
	v.line(x + 23, 540, x + 640, 540, Ink.EDGE)
	v.txt(x + 22, 565, "通关路线", 18, Ink.CREAM, 1)
	var info = "点击目的地，预览下一关"
	if node.get("detour", ""):
		var flag = node.get("flag", "")
		info = (
			("剧情选项  ·  " + Routes.flags(m).get(flag, "标记失效"))
			if flag
			else "开局选路  ·  " + Ink.FACTIONS[0] + "获胜后生效"
		)
	v.txt(x + 634, 565, info, 16, Ink.DIM, 0, 2, 484)
	var colors = [Ink.TEAMS[0], Ink.AQUA, Ink.TEAMS[1], Ink.GOLD]
	v.line(x + 95, 591, x + 569, 591, Ink.EDGE, 2)
	v.draw_circle(Vector2(x + 332, 591), 5, Ink.CREAM)
	for i in 4:
		var dest = node.get(["blue", "detour", "red", "draw"][i], "")
		var left = x + 21 + i * 158
		v.line(left + 74, 591, left + 74, 602, colors[i], 2)
		v.txt(
			left + 74,
			619,
			[Ink.FACTIONS[0] + "胜利", "岔路胜利", Ink.FACTIONS[1] + "胜利", "平局"][i],
			16,
			colors[i],
			1,
			1
		)
		var label = pack.maps[dest].name if dest else ("无分支" if i == 1 else "终点")
		v.button(
			left, 642, 148, 54, label, "dest" + str(i), visit.bind(dest), false, colors[i], 18, dest != ""
		)
