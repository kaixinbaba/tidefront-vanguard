extends RefCounted
## Read-only chart. Short campaigns use graph depth, large or disconnected ones paginate.
const Routes = preload("res://core/campaign.gd")
const Ink = preload("res://presentation/ink.gd")
const Chart = preload("res://presentation/chart.gd")
const PER_PAGE = 15
var tiles = Chart.new()
var points = {}
var chapter_ids = []
var page = 0
var pages = 1
var visited = []


func setup(tour, focus, trail):
	tiles.tiles.cache.clear()
	visited = trail
	chapter_ids = Routes.ordered(tour)
	page = int(chapter_ids.find(focus) / PER_PAGE)
	pages = ceili(float(chapter_ids.size()) / PER_PAGE)
	_layout(tour)


func _layout(tour):
	points.clear()
	var columns = [[tour.entry]]
	var placed = [tour.entry]
	var can_group = pages == 1
	while can_group and placed.size() < chapter_ids.size():
		var column = []
		for id in columns.back():
			for way in Routes.EXITS:
				var dest = tour.stages[id].get(way, "")
				if dest and not dest in placed:
					column.append(dest)
					placed.append(dest)
		if not column or column.size() > 3 or columns.size() >= 5:
			can_group = false
			break
		columns.append(column)
	if not can_group:
		var ids = chapter_ids.slice(page * PER_PAGE, (page + 1) * PER_PAGE)
		columns = []
		for i in range(0, ids.size(), 3):
			columns.append(ids.slice(i, i + 3))
	for c in columns.size():
		var group = columns[c]
		for r in group.size():
			var x = 640 + (c - (columns.size() - 1) * .5) * 242
			var y = 353 + (r - (group.size() - 1) * .5) * 165
			points[group[r]] = Vector2(x, y)


func move(room, cmd):
	if cmd in ["prev", "next"]:
		var index = chapter_ids.find(room.chapter)
		var step = 1 if cmd == "next" else -1
		var dest = posmod(index + step, chapter_ids.size())
		page = int(dest / PER_PAGE)
		_layout(room._tour())
		room._visit(chapter_ids[dest])
		return
	var deltas = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
	var direction = deltas[cmd]
	var best = INF
	var found = ""
	for id in points:
		var diff = points[id] - points[room.chapter]
		if diff.dot(direction) < 1:
			continue
		var score = diff.length() + 2.0 * absf(diff.cross(direction))
		if score < best:
			best = score
			found = id
	if found:
		room._visit(found)
	elif cmd in ["left", "right"] and pages > 1:
		flip(room, 1 if cmd == "right" else -1)


func flip(room, by):
	page = posmod(page + by, pages)
	_layout(room._tour())
	room._visit(points.keys()[0])


func _link(v, a, b, tint, selected):
	if a == b:
		return
	var dir = a.direction_to(b)
	var travel = minf(86.0 / maxf(.001, absf(dir.x)), 68.0 / maxf(.001, absf(dir.y)))
	var end = b - dir * (travel + 5)
	v.draw_dashed_line(a, end, tint, 4 if selected else 2, 9.0)
	var h = dir.orthogonal()
	v.draw_colored_polygon(PackedVector2Array([end, end - dir * 12 + h * 7, end - dir * 12 - h * 7]), tint)


func _island(v, key, location):
	var pack = v.pack
	var m = pack.maps[key]
	var current = key == v.chapter
	var hover = v.hot == "isle_" + key
	var edge = Ink.GOLD if current else Ink.AQUA if hover or key in visited else Ink.EDGE
	var x = location.x - 86
	var y = location.y - 68
	v.card(x, y, 172, 136, Ink.LIFT if current else Ink.INK, edge, true, 11)
	if current:
		v.draw_rect(Rect2(x - 4, y - 4, 180, 144), Ink.GOLD, false, 2)
	tiles.fit(m, Rect2(x + 12, y + 10, 148, 85))
	tiles.ground(v, pack, m, m.owners, v.tick, false)
	v.txt(location.x, y + 115, m.name, 18, Ink.CREAM if current else Ink.WHITE, 1, 1, 151)
	var badge = ""
	if visited and visited.back() == key:
		badge = "进度"
	elif key in visited:
		badge = "到过"
	elif key == v._tour().entry:
		badge = "起点"
	if badge:
		v.tag(x - 8, y - 5, badge, Ink.GOLD if badge == "起点" else Ink.AQUA, 51)
	v.hotspot(Rect2(x, y, 172, 136), "isle_" + key, v._visit.bind(key))


func draw(v):
	var tour = v._tour()
	var focus = v.chapter
	v.header("战役航线", "")
	v.txt(268, 52, tour.name, 23, Ink.WHITE, 1, 0, 315)
	v.txt(592, 52, "%d 关  ·  存档 %d" % [chapter_ids.size(), v.slot + 1], 17, Ink.DIM, 0, 0, 179)
	if pages > 1:
		v.button(795, 28, 52, 45, "‹", "lastpage", flip.bind(v, -1), false, Ink.AQUA, 24)
		v.txt(901, 51, "%d / %d" % [page + 1, pages], 17, Ink.CREAM, 1, 1)
		v.button(951, 28, 52, 45, "›", "nextpage", flip.bind(v, 1), false, Ink.AQUA, 24)
	v.button(1054, 28, 190, 45, "返回    " + v.key_text("Esc"), "back", v.toggle_map, false, Ink.GOLD, 17)
	for id in points:
		var node = tour.stages[id]
		var seen = []
		for way in ["blue", "detour", "red", "draw"]:
			var dest = node.get(way, "")
			if not dest in points or dest in seen:
				continue
			seen.append(dest)
			var active = id == focus
			var color = {"blue": Ink.BLUE, "detour": Ink.AQUA, "red": Ink.RED, "draw": Ink.GOLD}[way]
			_link(v, points[id], points[dest], color if active else Ink.EDGE, active)
	for key in points:
		_island(v, key, points[key])
	var stage = tour.stages[focus]
	var m = v.pack.maps[focus]
	v.card(36, 611, 1208, 108)
	v.txt(61, 644, m.name, 22, Ink.CREAM, 1, 0, 296)
	var mission = Routes.Assignment.label(stage.get("mission", {}))
	v.txt(61, 683, mission if mission else "沿用地图胜利条件", 17, Ink.GOLD, 1, 0, 297)
	var description = stage.get("brief", "")
	v.lines(372, 650, description if description else m.desc, 419, 17, Ink.WHITE, 26, 2)
	v.button(800, 635, 192, 58, "关卡详情   " + v.key_text("Enter"), "info", v.toggle_map, false, Ink.BLUE, 18)
	v.button(1006, 635, 213, 58, "从本关练习   " + v.key_text("F"), "rehearse", v.practice, true, Ink.GOLD, 18)
	v.hints([["↑ ↓ ← →", "选关"], ["Q", "上一关"], ["Tab", "下一关"], ["Enter", "查看"], ["F", "练习不存档"], ["Esc", "返回"]])
