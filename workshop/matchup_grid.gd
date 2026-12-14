extends RefCounted
## Draw only a 12 x 12 window. Paging follows either cursor when a content pack is larger.
const Pair = preload("res://core/matchups.gd")
const Ink = preload("res://presentation/ink.gd")
const SIZE = 12
const LEFT = 319
const TOP = 210
const STEP = Vector2(43, 31)
var cached = {}
var signature = []


func select(desk, source, target):
	desk.doc.select("units", source)
	desk.trial.target = target
	desk.inspect.rebuild.call_deferred(false)
	desk.feedback(
		"已选 · " + desk.doc.data.units[source].name + " → " + desk.doc.data.units[target].name, false
	)
	desk.queue_redraw()


func move(desk, dx: int, dy: int):
	var ids = desk.doc.data.units.keys()
	var x = posmod(ids.find(desk.trial.target) + dx, ids.size())
	var y = posmod(ids.find(desk.doc.current.units) + dy, ids.size())
	select(desk, ids[y], ids[x])


func page(desk, axis, delta):
	var ids = desk.doc.data.units.keys()
	var selected = ids.find(desk.trial.target if axis == 0 else desk.doc.current.units)
	var pages = ceili(ids.size() / float(SIZE))
	var next_page = posmod(int(selected / SIZE) + delta, pages)
	var dest = mini(next_page * SIZE + selected % SIZE, ids.size() - 1)
	move(desk, dest - selected if axis == 0 else 0, dest - selected if axis == 1 else 0)


func _sample(desk):
	var d = desk.doc
	var t = desk.trial
	var key = [
		d.revision,
		d.map_id,
		d.current.units,
		t.target,
		t.hp.duplicate(),
		t.officers.duplicate(),
		t.ground.duplicate(),
		t.distance,
		t.weather,
		t.first
	]
	if signature != key:
		signature = key
		cached = t.resolve(d)
	return cached


func paint(v):
	var trial = v.trial
	var doc = v.doc
	trial.ensure(doc)
	var units = doc.data.units
	var keys = units.keys()
	var src = doc.current.units
	var dst = trial.target
	var col_start = int(keys.find(dst) / SIZE) * SIZE
	var row_start = int(keys.find(src) / SIZE) * SIZE
	var focus = v.nav.zone == "matrix"
	v.txt(208, 143, "基础伤害", 23, Ink.CREAM, 1)
	v.txt(326, 144, "先手 ↓    受击 →", 16, Ink.DIM, 1)
	v.txt(527, 144, "继承", 15, Ink.DIM, 0)
	v.txt(590, 144, "已设", 15, Ink.AQUA, 1)
	v.txt(653, 144, "— 禁用", 15, Ink.RED, 0)
	v.tag(730, 131, "%d × %d" % [keys.size(), keys.size()], Ink.GOLD if focus else Ink.AQUA, 98)
	var total = ceili(keys.size() / float(SIZE))
	var cols = mini(keys.size() - col_start, SIZE)
	var rows = mini(keys.size() - row_start, SIZE)
	var hover_types = []
	v.card(203, 168, 633, 420, Ink.BASE, Ink.GOLD if focus else Ink.EDGE, false, 4)
	v.txt(260, 190, "攻击方", 15, Ink.DIM, 1, 1)
	for x in cols:
		var target = keys[x + col_start]
		var px = LEFT + x * STEP.x
		if target == dst:
			v.box(px, TOP - 39, 41, rows * STEP.y + 37, Color("314b64"))
		v.draw_texture_rect(
			v.chart.pieces.for_unit(units[target], 1 - trial.first), Rect2(px + 3, TOP - 38, 36, 36), false
		)
	for y in rows:
		var source = keys[y + row_start]
		var py = TOP + STEP.y * y
		if source == src:
			v.box(206, py, 626, 29, Color("2c4c66"))
		v.draw_texture_rect(
			v.chart.pieces.for_unit(units[source], trial.first), Rect2(206, py - 1, 30, 30), false
		)
		v.txt(238, py + 15, units[source].name, 15, Ink.CREAM if source == src else Ink.WHITE, 1, 0, 77)
		for x in cols:
			var target = keys[x + col_start]
			var row = units[source]
			var value = Pair.base(row, target, units[target])
			var custom = row.get("matchups", {}).has(target)
			var color = Ink.AQUA if custom else Ink.DIM
			var active = source == src and target == dst
			var key = "pair_%d_%d" % [y, x]
			var hover = v.hot == key
			var px = LEFT + STEP.x * x
			var box = Rect2(px, py, 41, 29)
			var fill = Ink.INK.lerp(Color("225678"), minf(value / 115.0, 1.0))
			if value == 0:
				fill = Color("261f34")
				color = Ink.RED
			if hover:
				hover_types = [source, target]
			if active:
				fill = Ink.GOLD
				color = Ink.INK
			v.draw_rect(box, fill)
			if hover or custom:
				v.draw_rect(box, Ink.CREAM if hover else Ink.AQUA, false, 1)
			if custom:
				v.box(px, py, 5, 5, Ink.INK if active else Ink.AQUA)
			v.txt(px + 20.5, py + 14, Pair.label(value) if value else "—", 16, color, 2, 1, 38)
			v.hotspot(Rect2(px, py, STEP.x, STEP.y), key, select.bind(v, source, target))
	var sample = _sample(v)
	v.txt(210, 615, units[src].name + "  →  " + units[dst].name, 19, Ink.CREAM, 1, 0, 338)
	var base = Pair.base(units[src], dst, units[dst])
	v.txt(827, 615, "基础  " + Pair.label(base), 20, Ink.GOLD, 1, 2, 225)
	if sample.error:
		v.txt(210, 649, sample.error, 17, Ink.RED, 1, 0, 618)
	else:
		var fx = sample.event
		v.txt(210, 649, "先手损失  −%d" % fx.back, 17, Ink.TEAMS[trial.first], 1)
		v.txt(400, 649, "受击损失  −%d" % -fx.delta, 17, Ink.TEAMS[1 - trial.first], 1)
		v.txt(827, 649, "%d 格  /  %s" % [sample.range, "反击" if fx.back else "无反击"], 17, Ink.DIM, 1, 2)
	if total > 1:
		for axis in 2:
			var x = 210 + 331 * axis
			var page_num = int((col_start if axis == 0 else row_start) / SIZE) + 1
			v.button(x, 672, 44, 34, "‹", "pl%d" % axis, page.bind(v, axis, -1), false, Ink.AQUA, 18)
			v.txt(
				x + 134,
				690,
				("受击列" if axis == 0 else "先手行") + "  %d / %d" % [page_num, total],
				16,
				Ink.WHITE,
				1,
				1
			)
			v.button(x + 226, 672, 44, 34, "›", "pr%d" % axis, page.bind(v, axis, 1), false, Ink.AQUA, 18)
	elif not hover_types.is_empty():
		var a = units[hover_types[0]]
		var d = units[hover_types[1]]
		v.txt(
			210,
			692,
			"指向  " + a.name + "  →  " + d.name + "     " + Pair.label(Pair.base(a, hover_types[1], d)),
			16,
			Ink.DIM,
			0,
			0,
			610
		)
	else:
		v.txt(210, 692, "点击格子修改这一对。地形、兵力和指挥官会影响实际损失。", 16, Ink.DIM, 0, 0, 610)
