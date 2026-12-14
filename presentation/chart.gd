extends RefCounted
const Edition = preload("res://core/edition.gd")
const Tiles = preload("res://presentation/tiles.gd")
const Pieces = preload("res://presentation/pieces.gd")
var tiles = Tiles.new()
var pieces = Pieces.new()
var rect = Rect2()
var w = 0
var h = 0
var step = 0
var frame = 0


func fit(m: Dictionary, bounds: Rect2):
	w = int(m.w)
	h = int(m.h)
	step = floori(minf(bounds.size.x / w, bounds.size.y / h))
	var total = Vector2(w * step, h * step)
	rect = Rect2((bounds.get_center() - total / 2).round(), total)


func cell(p: int) -> Rect2:
	return Rect2(rect.position + Vector2((p % w) * step, int(p / w) * step), Vector2(step, step))


func find(where: Vector2) -> int:
	if not rect.has_point(where) or step == 0:
		return -1
	var pt = (where - rect.position) / step
	return floori(pt.y) * w + floori(pt.x)


func ground(view, pack, m, owners, tick, grid = true):
	view.draw_rect(rect.grow(6), Color("0a1d31"))
	view.draw_rect(rect.grow(3), Color("ffdf95"))
	var frame = int(tick * 1.7) % 2
	for i in m.tiles.size():
		var tile = tiles.get_tile(pack, m, i, int(owners[i]), frame)
		view.draw_texture_rect(tile, cell(i), false)
		if owners[i] != -1 and pack.terrain[m.tiles[i]].role != "":
			var corner = cell(i).end
			var dw = maxi(5, int(step * 0.33))
			var dh = maxi(4, int(step * 0.21))
			view.draw_rect(Rect2(corner.x - dw - 2, corner.y - dh - 2, dw + 2, dh + 2), Color("182a40"))
			view.draw_rect(
				Rect2(corner.x - dw - 1, corner.y - dh - 1, dw, dh),
				(
					view.TEAMS[int(owners[i])]
					if Edition.enabled
					else (Color("2e8dff") if owners[i] == 0 else Color("fa4a32"))
				)
			)
			if owners[i] == 1:
				view.draw_rect(Rect2(corner.x - int(dw / 2) - 1, corner.y - dh - 1, 2, dh), Color("ffebc1"))
	if grid:
		for x in range(1, w):
			var sx = rect.position.x + x * step
			view.draw_line(
				Vector2(sx, rect.position.y),
				Vector2(sx, rect.end.y),
				Color("14424e60") if Edition.enabled else Color("14424e42")
			)
		for y in range(1, h):
			var sy = rect.position.y + y * step
			view.draw_line(
				Vector2(rect.position.x, sy),
				Vector2(rect.end.x, sy),
				Color("14424e60") if Edition.enabled else Color("14424e42")
			)


func highlight(view, p, shade, edge = Color.TRANSPARENT):
	var area = cell(p).grow(-1)
	view.draw_rect(area, shade)
	if edge != Color.TRANSPARENT:
		view.draw_rect(area, edge, false, 2)


func cursor(view, p, tick, color = Color("ffdf57")):
	if p < 0 or p >= w * h:
		return
	var area = cell(p).grow(1 + floori(sin(tick * 5.0)))
	var size = clampi(int(step / 4), 5, 17)
	var thickness = 4 if step > 31 else 3
	for dx in [0, 1]:
		for dy in [0, 1]:
			var v = area.position + Vector2(dx, dy) * area.size
			var horizontal = Rect2(v.x - size * dx, v.y - thickness * dy, size, thickness)
			var vertical = Rect2(v.x - thickness * dx, v.y - size * dy, thickness, size)
			for q in [horizontal, vertical]:
				view.draw_rect(q.grow(2), Color("132537"))
			for q in [horizontal, vertical]:
				view.draw_rect(q, color)


func path(view, route):
	for i in range(1, route.size()):
		var a = cell(route[i - 1]).get_center()
		var b = cell(route[i]).get_center()
		view.draw_line(a, b, Color("164567"), 8)
		view.draw_line(a, b, Color("fff293"), 4)
		view.draw_rect(Rect2(b - Vector2(4, 4), Vector2(8, 8)), Color("fff293"))


func army(view, pack, units, tick, skip = -1, mini = false):
	frame = 0 if mini else int(tick * 3.2) % 2
	for u in units:
		if u.get("id", -2) == skip:
			continue
		var shift = Vector2.ZERO
		if pack.units[u.type].domain == "sky" and not mini:
			shift.y = roundf(sin(tick * 3 + u.pos) * 2.0)
		unit(view, pack, u, cell(int(u.pos)).position + shift, mini)


func unit(view, pack, u, position, mini = false, alpha = 1.0):
	var def = pack.units[u.type]
	var area = Rect2(position, Vector2(step, step))
	var spent = u.get("done", false) and not mini
	var tint = (
		Color("879ba3")
		if spent and (not Edition.enabled or def.has("red_png" if u.side else "blue_png"))
		else Color.WHITE
	)
	tint.a = alpha
	var icon = pieces.for_unit(def, int(u.side), 0 if spent else frame, mini or step <= 32, spent)
	if Edition.enabled:
		var push = 1 if mini or step < 40 else 2
		var halo = Color(1, .98, .85, (.69 if not spent else .34) * alpha)
		var mask = Edition.silhouette(icon)
		for direction in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
			view.draw_texture_rect(mask, Rect2(position + direction * push, area.size), false, halo)
		view.draw_texture_rect(
			mask, Rect2(position + Vector2.DOWN * push, area.size), false, Color(0, .04, .1, alpha * .72)
		)
		var side_color = view.TEAMS[int(u.side)]
		if not mini and step >= 30:
			view.box(position.x + step - 13, position.y + step - 7, 12, 6, Color(.06, .1, .16, alpha))
			view.box(position.x + step - 12, position.y + step - 6, 10, 4, Color(side_color, alpha))
	view.draw_texture_rect(icon, area, false, tint)
	if mini or alpha < 0.9:
		return
	var x = position.x
	var y = position.y
	var hp = u.get("hp", 100)
	var band = clampi(int(step * 0.35), 9, 20)
	var side_color = (
		view.TEAMS[int(u.side)] if Edition.enabled else (Color("4abbff") if u.side == 0 else Color("ff745d"))
	)
	var amount = clampi(ceili(hp / 10.0), 1, 10)
	if step >= 32 and hp < 100:
		var label_width = band + 4 if amount == 10 else band - 1
		view.box(x + 1, y + step - band, label_width, band, Color("0b182c"))
		view.box(x + 1, y + step - 3, label_width, 3, side_color)
		view.txt(
			x + 1 + label_width * 0.5,
			y + step - band * 0.5 - 1,
			amount,
			band - 2,
			Color("ffb067") if hp < 40 else Color.WHITE,
			2,
			1
		)
	elif hp < 100:
		view.box(x + 1, y + step - 5, step - 2, 5, Color("14283f"))
		view.box(x + 2, y + step - 4, roundi((step - 4) * hp / 100.0), 3, side_color)
	if u.has("cargo") or u.get("submerged", false):
		view.box(x + step - 15, y + 1, 15, 14, Color("102439"))
		if u.has("cargo"):
			view.txt(x + step - 8, y + 8, str(u.cargo.size()), 12, Color("ffce55"), 2, 1)
		else:
			for k in 2:
				view.box(x + step - 13, y + 5 + k * 4, 10, 2, Color("62ffff"))
	if spent:
		var v = area.end - Vector2(12, 12)
		view.box(v.x, v.y, 11, 11, Color("112b40"))
		view.line(v.x + 1, v.y + 5, v.x + 5, v.y + 9, Color("9dc2d5"), 2)
		view.line(v.x + 5, v.y + 9, v.x + 10, v.y + 2, Color("9dc2d5"), 2)
	if u.get("progress", 0) > 0:
		view.box(x + step - 17, y + 1, 16, 16, Color("11263a"))
		view.box(x + step - 14, y + 4, 2, 10, Color.WHITE)
		view.box(x + step - 12, y + 4, 8, 6, Color("ffd858"))


## A hollow diamond leaves the unit and map texture visible underneath.
func marker(view, p, t):
	if p < 0 or p >= w * h:
		return
	var center = cell(p).get_center()
	var r = maxf(4, step * (0.42 + 0.035 * sin(t * 4.5)))
	var pts = PackedVector2Array()
	for d in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		pts.append(center + d * r)
	view.draw_polyline(pts, Color("493024"), 5 if step >= 22 else 3)
	view.draw_polyline(pts, Color("ffde47"), 3 if step >= 22 else 1)
